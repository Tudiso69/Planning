import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../services/webrtc_service.dart';
import '../services/api_service.dart';

class CallScreen extends StatefulWidget {
  final WebRTCService? webrtcService;
  final String? destinationUserId;
  final String? destinationName;
  final bool isIncoming;

  const CallScreen({
    Key? key,
    this.webrtcService,
    this.destinationUserId,
    this.destinationName,
    this.isIncoming = false,
  }) : super(key: key);

  @override
  CallScreenState createState() => CallScreenState();
}

class CallScreenState extends State<CallScreen> {
  late final WebRTCService webrtcService;
  String statusText = "";
  bool isMuted = false;
  bool isSpeakerOn = false;
  DateTime? callStartTime;
  DateTime? callEndTime;
  String callStatus = "failed";
  bool callHistorySaved = false;

  @override
  void initState() {
    super.initState();
    webrtcService = widget.webrtcService ?? WebRTCService.instance;
    setupCallbacks();

    if (widget.isIncoming) {
      statusText = "Connexion en cours...";
      callStatus = "incoming";
    } else {
      statusText = "Appel sortant...";
      callStatus = "outgoing";
      initiateCall();
    }
  }

  void setupCallbacks() {
    webrtcService.onCallStateChanged = (state) {
      if (!mounted) return;
      setState(() {
        switch (state) {
          case CallState.connecting:
            statusText = "Connexion...";
            break;
          case CallState.ringing:
            statusText = "Sonnerie...";
            break;
          case CallState.connected:
            statusText = "En communication";
            callStatus = "completed";
            // ✅ Timer démarre EXACTEMENT ici
            if (callStartTime == null) {
              callStartTime = DateTime.now();
            }
            break;
          case CallState.ended:
            statusText = "Appel terminé";
            callEndTime = DateTime.now();
            saveCallHistory();
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) Navigator.pop(context);
            });
            break;
          default:
            break;
        }
      });
    };
  }

  Future<void> initiateCall() async {
    try {
      await webrtcService.makeCall(widget.destinationUserId!);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        statusText = "Erreur: $e";
        callStatus = "failed";
      });
    }
  }

  Future<void> saveCallHistory() async {
    if (callHistorySaved) return;
    callHistorySaved = true;

    final duration = (callEndTime != null && callStartTime != null)
        ? callEndTime!.difference(callStartTime!).inSeconds
        : 0;

    String finalStatus = callStatus;
    if ((callStatus == "incoming" || callStatus == "outgoing") && duration == 0) {
      finalStatus = "no_answer";
    }

    try {
      final receiverId = int.tryParse(widget.destinationUserId ?? "0") ?? 0;
      if (receiverId == 0) {
        print("⚠️ receiverId est 0, impossible de sauvegarder");
        return;
      }

      print("💾 Sauvegarde historique: $finalStatus, durée: ${duration}s, receiverId: $receiverId");

      final result = await ApiService.saveCallHistory(
        receiverId: receiverId,
        callStatus: finalStatus,
        durationSeconds: duration,
        startedAt: callStartTime ?? DateTime.now(),
        endedAt: callEndTime,
      );

      if (result['success']) {
        print("✅ Historique sauvegardé avec succès");
      } else {
        print("❌ Échec sauvegarde historique: ${result['message']}");
      }
    } catch (e) {
      print("❌ Erreur sauvegarde historique: $e");
    }
  }

  void handleEndCall() {
    setState(() {
      callEndTime = DateTime.now();
    });
    webrtcService.endCall();
  }

  void handleReject() {
    setState(() {
      callEndTime = DateTime.now();
      callStatus = "rejected";
    });
    webrtcService.rejectCall();
    saveCallHistory();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(height: 50),
            Column(
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.cyan.shade600,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.person, size: 60, color: Colors.white),
                ),
                const SizedBox(height: 20),
                Text(
                  widget.destinationName ?? "Inconnu",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  statusText,
                  style: const TextStyle(color: Colors.white70, fontSize: 18),
                ),
                if (webrtcService.callState == CallState.connected &&
                    callStartTime != null)
                  buildCallTimer(),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(40),
              child: buildActiveCallButtons(),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildCallTimer() {
    return StreamBuilder(
      stream: Stream.periodic(const Duration(seconds: 1)),
      builder: (context, snapshot) {
        if (callStartTime == null) return const SizedBox.shrink();
        final duration = DateTime.now().difference(callStartTime!);
        final minutes = duration.inMinutes.toString().padLeft(2, '0');
        final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            "$minutes:$seconds",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      },
    );
  }

  Widget buildActiveCallButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        buildCallButton(
          icon: isMuted ? Icons.mic_off : Icons.mic,
          color: isMuted ? Colors.red : Colors.white,
          onPressed: () {
            setState(() {
              isMuted = !isMuted;
              if (webrtcService.localStream != null &&
                  webrtcService.localStream!.getAudioTracks().isNotEmpty) {
                webrtcService.localStream!.getAudioTracks()[0].enabled =
                !isMuted;
              }
            });
          },
        ),
        buildCallButton(
          icon: Icons.call_end,
          color: Colors.red,
          size: 70,
          onPressed: handleEndCall,
        ),
        buildCallButton(
          icon: isSpeakerOn ? Icons.volume_up : Icons.volume_off,
          color: Colors.white,
          onPressed: () {
            setState(() {
              isSpeakerOn = !isSpeakerOn;
              // Helper.setSpeakerphoneOn(isSpeakerOn) si tu as la classe Helper
            });
          },
        ),
      ],
    );
  }

  Widget buildCallButton({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    double size = 60,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
      ),
      child: IconButton(
        icon: Icon(icon),
        color: color,
        iconSize: size * 0.5,
        onPressed: onPressed,
      ),
    );
  }

  @override
  void dispose() {
    if (webrtcService.callState != CallState.idle &&
        webrtcService.callState != CallState.ended) {
      callEndTime = DateTime.now();
      callStatus = "cancelled";
      saveCallHistory();
      webrtcService.endCall();
    }
    super.dispose();
  }
}
