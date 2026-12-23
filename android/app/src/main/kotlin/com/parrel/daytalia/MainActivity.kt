package com.parrel.daytalia

import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.util.Log
import androidx.core.content.ContextCompat
import com.google.android.gms.auth.api.phone.SmsRetriever
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Status
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
	private val tag = "DaytaliaMainActivity"
	private val restartChannel = "daytalia/app_restart"
	private val smsConsentChannelName = "daytalia/sms_consent"
	private val smsConsentRequestCode = 4012

	private var smsConsentChannel: MethodChannel? = null
	private var smsConsentReceiver: BroadcastReceiver? = null
	private var isSmsReceiverRegistered = false

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)

		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, restartChannel).setMethodCallHandler { call, result ->
			when (call.method) {
				"restartApp" -> {
					restartApp()
					result.success(null)
				}
				else -> result.notImplemented()
			}
		}

		smsConsentChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsConsentChannelName).apply {
			setMethodCallHandler { call, result ->
				when (call.method) {
					"startListening" -> {
						// Désactivé volontairement : le popup SMS User Consent (startActivityForResult)
						// provoquait une fermeture brutale sur certains appareils Android.
						// L'autofill natif Android (AutofillHints.oneTimeCode) + Firebase verificationCompleted
						// assurent le remplissage automatique sans crash.
						unregisterSmsConsentReceiver()
						result.success(false)
					}
					"stopListening" -> {
						unregisterSmsConsentReceiver()
						result.success(null)
					}
					else -> result.notImplemented()
				}
			}
		}
	}

	private fun startSmsUserConsent(): Boolean {
		unregisterSmsConsentReceiver()

		if (isFinishing || isDestroyed) {
			return false
		}

		val receiver = object : BroadcastReceiver() {
			override fun onReceive(context: Context, intent: Intent) {
				try {
					if (SmsRetriever.SMS_RETRIEVED_ACTION != intent.action) return
					val extras = intent.extras ?: return
					val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
						extras.getParcelable(SmsRetriever.EXTRA_STATUS, Status::class.java)
					} else {
						@Suppress("DEPRECATION")
						extras.get(SmsRetriever.EXTRA_STATUS) as? Status
					} ?: return

					when (status.statusCode) {
						CommonStatusCodes.SUCCESS -> {
							val consentIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
								extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT, Intent::class.java)
							} else {
								@Suppress("DEPRECATION")
								extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT)
							}
							if (consentIntent != null && !isFinishing && !isDestroyed) {
								// Vérifie que l'intent pointe vers Google Play Services pour éviter les SecurityException
								val component = consentIntent.resolveActivity(packageManager)
								if (component != null) {
									@Suppress("DEPRECATION")
									startActivityForResult(consentIntent, smsConsentRequestCode)
								} else {
									Log.w(tag, "SMS consent intent has no resolvable activity")
									unregisterSmsConsentReceiver()
								}
							} else {
								unregisterSmsConsentReceiver()
							}
						}
						CommonStatusCodes.TIMEOUT -> {
							unregisterSmsConsentReceiver()
						}
					}
				} catch (e: ActivityNotFoundException) {
					Log.w(tag, "SMS consent activity not found", e)
					unregisterSmsConsentReceiver()
				} catch (e: SecurityException) {
					Log.e(tag, "SecurityException handling SMS consent intent", e)
					unregisterSmsConsentReceiver()
				} catch (e: Exception) {
					Log.e(tag, "Unexpected error handling SMS consent broadcast", e)
					unregisterSmsConsentReceiver()
				}
			}
		}

		return try {
			smsConsentReceiver = receiver
			val intentFilter = IntentFilter(SmsRetriever.SMS_RETRIEVED_ACTION)
			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
				ContextCompat.registerReceiver(
					this,
					receiver,
					intentFilter,
					SmsRetriever.SEND_PERMISSION,
					null,
					ContextCompat.RECEIVER_EXPORTED,
				)
			} else {
				@Suppress("UnspecifiedRegisterReceiverFlag")
				registerReceiver(receiver, intentFilter, SmsRetriever.SEND_PERMISSION, null)
			}
			isSmsReceiverRegistered = true

			SmsRetriever.getClient(this).startSmsUserConsent(null)
				.addOnFailureListener { e ->
					Log.w(tag, "startSmsUserConsent failed", e)
					unregisterSmsConsentReceiver()
				}
			true
		} catch (e: Exception) {
			Log.e(tag, "Failed to start SMS User Consent listener", e)
			unregisterSmsConsentReceiver()
			false
		}
	}

	private fun unregisterSmsConsentReceiver() {
		if (isSmsReceiverRegistered && smsConsentReceiver != null) {
			try {
				unregisterReceiver(smsConsentReceiver)
			} catch (_: Exception) {
				// Receiver was already unregistered
			}
		}
		isSmsReceiverRegistered = false
		smsConsentReceiver = null
	}

	@Suppress("DEPRECATION")
	override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
		super.onActivityResult(requestCode, resultCode, data)
		if (requestCode == smsConsentRequestCode) {
			unregisterSmsConsentReceiver()
			try {
				if (resultCode == Activity.RESULT_OK && data != null) {
					val message = data.getStringExtra(SmsRetriever.EXTRA_SMS_MESSAGE)
					if (!message.isNullOrEmpty()) {
						val codeMatch = Regex("\\b(\\d{6})\\b").find(message)
						val code = codeMatch?.groupValues?.getOrNull(1)
						if (!code.isNullOrEmpty()) {
							runOnUiThread {
								try {
									smsConsentChannel?.invokeMethod("onSmsCodeReceived", code)
								} catch (e: Exception) {
									Log.e(tag, "Failed to deliver SMS code to Flutter", e)
								}
							}
						}
					}
				}
			} catch (e: Exception) {
				Log.e(tag, "Error processing SMS consent activity result", e)
			}
		}
	}

	override fun onDestroy() {
		unregisterSmsConsentReceiver()
		smsConsentChannel?.setMethodCallHandler(null)
		super.onDestroy()
	}

	private fun restartApp() {
		val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
		if (launchIntent != null) {
			launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)

			val pendingIntentFlags = PendingIntent.FLAG_CANCEL_CURRENT or
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

			val pendingIntent = PendingIntent.getActivity(
				this,
				0,
				launchIntent,
				pendingIntentFlags,
			)

			val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
			alarmManager.set(
				AlarmManager.RTC,
				System.currentTimeMillis() + 100,
				pendingIntent,
			)
		}

		finishAffinity()
		android.os.Process.killProcess(android.os.Process.myPid())
	}
}
