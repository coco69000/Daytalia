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
	private var isActivityResumed = false
	private var isLaunchingConsent = false
	private var pendingConsentIntent: Intent? = null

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
						val started = startSmsUserConsent()
						result.success(started)
					}
					"stopListening" -> {
						pendingConsentIntent = null
						isLaunchingConsent = false
						unregisterSmsConsentReceiver()
						result.success(null)
					}
					else -> result.notImplemented()
				}
			}
		}
	}

	override fun onResume() {
		super.onResume()
		isActivityResumed = true
		val queuedIntent = pendingConsentIntent
		if (queuedIntent != null) {
			pendingConsentIntent = null
			window?.decorView?.post {
				launchConsentIntentSafely(queuedIntent)
			}
		}
	}

	override fun onPause() {
		isActivityResumed = false
		super.onPause()
	}

	private fun startSmsUserConsent(): Boolean {
		pendingConsentIntent = null
		isLaunchingConsent = false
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
							unregisterSmsConsentReceiver()
							val consentIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
								extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT, Intent::class.java)
							} else {
								@Suppress("DEPRECATION")
								extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT)
							}
							if (consentIntent != null && !isFinishing && !isDestroyed) {
								if (isActivityResumed) {
									runOnUiThread {
										launchConsentIntentSafely(consentIntent)
									}
								} else {
									// Diffère l'affichage jusqu'au retour au premier plan (ex: après reCAPTCHA)
									pendingConsentIntent = consentIntent
								}
							}
						}
						CommonStatusCodes.TIMEOUT -> {
							pendingConsentIntent = null
							unregisterSmsConsentReceiver()
						}
					}
				} catch (t: Throwable) {
					Log.e(tag, "Unexpected error handling SMS consent broadcast", t)
					pendingConsentIntent = null
					unregisterSmsConsentReceiver()
				}
			}
		}

		return try {
			smsConsentReceiver = receiver
			val intentFilter = IntentFilter(SmsRetriever.SMS_RETRIEVED_ACTION)
			ContextCompat.registerReceiver(
				this,
				receiver,
				intentFilter,
				SmsRetriever.SEND_PERMISSION,
				null,
				ContextCompat.RECEIVER_EXPORTED,
			)
			isSmsReceiverRegistered = true

			SmsRetriever.getClient(this).startSmsUserConsent(null)
				.addOnFailureListener { e ->
					Log.w(tag, "startSmsUserConsent failed", e)
					unregisterSmsConsentReceiver()
				}
			true
		} catch (t: Throwable) {
			Log.e(tag, "Failed to start SMS User Consent listener", t)
			unregisterSmsConsentReceiver()
			false
		}
	}

	private fun launchConsentIntentSafely(consentIntent: Intent) {
		if (isFinishing || isDestroyed || isLaunchingConsent) {
			return
		}
		if (!isActivityResumed) {
			pendingConsentIntent = consentIntent
			return
		}
		try {
			// Vérifie que l'intent pointe bien vers Google Play Services (protection Intent Redirection)
			val resolved = consentIntent.resolveActivity(packageManager)
			val targetPackage = resolved?.packageName ?: consentIntent.component?.packageName
			if (targetPackage != "com.google.android.gms") {
				Log.w(tag, "Refused SMS consent intent with unexpected package: $targetPackage")
				return
			}
			isLaunchingConsent = true
			@Suppress("DEPRECATION")
			startActivityForResult(consentIntent, smsConsentRequestCode)
		} catch (e: ActivityNotFoundException) {
			isLaunchingConsent = false
			Log.w(tag, "SMS consent activity not found", e)
		} catch (e: SecurityException) {
			isLaunchingConsent = false
			Log.e(tag, "SecurityException launching SMS consent intent", e)
		} catch (t: Throwable) {
			isLaunchingConsent = false
			Log.e(tag, "Unexpected error launching SMS consent intent", t)
		}
	}

	private fun unregisterSmsConsentReceiver() {
		if (isSmsReceiverRegistered && smsConsentReceiver != null) {
			try {
				unregisterReceiver(smsConsentReceiver)
			} catch (_: Throwable) {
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
			isLaunchingConsent = false
			pendingConsentIntent = null
			unregisterSmsConsentReceiver()
			try {
				if (resultCode == Activity.RESULT_OK && data != null) {
					val message = data.getStringExtra(SmsRetriever.EXTRA_SMS_MESSAGE)
					if (!message.isNullOrEmpty()) {
						val codeMatch = Regex("(?<!\\d)(\\d{6})(?!\\d)").find(message)
						val code = codeMatch?.groupValues?.getOrNull(1)
						if (!code.isNullOrEmpty() && !isFinishing && !isDestroyed) {
							runOnUiThread {
								try {
									if (!isFinishing && !isDestroyed && flutterEngine != null) {
										smsConsentChannel?.invokeMethod("onSmsCodeReceived", code)
									}
								} catch (t: Throwable) {
									Log.e(tag, "Failed to deliver SMS code to Flutter", t)
								}
							}
						}
					}
				}
			} catch (t: Throwable) {
				Log.e(tag, "Error processing SMS consent activity result", t)
			}
		}
	}

	override fun onDestroy() {
		pendingConsentIntent = null
		isLaunchingConsent = false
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
