import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

const String kDefaultAiModel = 'Qwen/Qwen2.5-7B-Instruct';
const String kVipAiModel = 'deepseek-ai/DeepSeek-V3';

Future<String> resolveAiModel({bool? isVip}) async {
  if (isVip != null) {
    return isVip ? kVipAiModel : kDefaultAiModel;
  }

  final user = FirebaseAuth.instance.currentUser;
  if (user == null) {
    return kDefaultAiModel;
  }

  try {
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final vip = userDoc.data()?['isVip'] ?? false;
    return vip ? kVipAiModel : kDefaultAiModel;
  } catch (_) {
    return kDefaultAiModel;
  }
}