import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../services/webrtc_service.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';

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
  late final WebRTCService _webrtcService;
  String _statusText = '';
  bool _isMuted = false;
  DateTime? _callStartTime; // ✅ Ne plus initialiser dans initState
  DateTime? _callEndTime;
  String _callStatus = 'failed';
  bool _callHistorySaved = false;
  bool _isDisposed = false;

  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  @override
  void initState() {
    super.initState();
    _webrtcService = widget.webrtcService ?? WebRTCService();

    NotificationService().cancelCallNotification();

    _initRenderers();
    _setupCallbacks();

    // ✅ CORRECTION : Ne pas initialiser callStartTime ici
    if (widget.isIncoming) {
      _statusText = 'Appel entrant...';
      _callStatus = 'incoming';
    } else {
      _statusText = 'Connexion...';
      _callStatus = 'outgoing';
      _initiateCall();
    }

    NotificationService().onCallEndedFromNotification = () {
      if (!_isDisposed && mounted) {
        print('🔴 Appel terminé via notification, fermeture écran');
        _handleCallEnded();
      }
    };
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
  }

  void _setupCallbacks() {
    _webrtcService.onCallStateChanged = (state) {
      if (!mounted || _isDisposed) return;

      setState(() {
        switch (state) {
          case CallState.connecting:
            _statusText = 'Connexion...';
            break;
          case CallState.ringing:
            _statusText = 'Sonnerie...';
            break;
          case CallState.connected:
          // ✅ CORRECTION : Démarrer le compteur SEULEMENT ici
            if (_callStartTime == null) {
              _callStartTime = DateTime.now();
              print('⏱️ Compteur démarré à $_callStartTime');
            }
            _statusText = 'En communication';
            _callStatus = 'completed';
            break;
          case CallState.ended:
            _handleCallEnded();
            break;
          default:
            break;
        }
      });
    };

    // ✅ Gérer le flux audio distant
    _webrtcService.onRemoteStream = (stream) {
      if (!mounted || _isDisposed) return;
      print('🔊 Stream distant reçu');
      setState(() {
        _remoteRenderer.srcObject = stream;
      });
    };
  }

  Future<void> _initiateCall() async {
    try {
      await _webrtcService.makeCall(widget.destinationUserId!);
    } catch (e) {
      if (!mounted || _isDisposed) return;
      setState(() {
        _statusText = 'Erreur: $e';
        _callStatus = 'failed';
      });
    }
  }

  void _handleCallEnded() {
    if (_isDisposed) return;

    setState(() {
      _statusText = 'Appel terminé';
      _callEndTime = DateTime.now();
    });

    _saveCallHistory();

    Future.delayed(Duration(seconds: 1), () {
      if (mounted && !_isDisposed) {
        Navigator.pop(context);
      }
    });
  }

  Future<void> _saveCallHistory() async {
    if (_callHistorySaved || _isDisposed) return;
    _callHistorySaved = true;

    // ✅ CORRECTION : Calculer la durée correctement
    final duration = _callEndTime != null && _callStartTime != null
        ? _callEndTime!.difference(_callStartTime!).inSeconds
        : 0;

    String finalStatus;
    if (_callStatus == 'completed' && duration > 0) {
      finalStatus = 'completed';
    } else if (_callStatus == 'incoming' || _callStatus == 'outgoing') {
      finalStatus = 'no-answer';
    } else if (_callStatus == 'rejected') {
      finalStatus = 'rejected';
    } else {
      finalStatus = 'failed';
    }

    try {
      final receiverId = int.tryParse(widget.destinationUserId ?? '0');
      if (receiverId == null || receiverId == 0) return;

      print('💾 Sauvegarde: $finalStatus, durée: ${duration}s');

      final result = await ApiService.saveCallHistory(
        receiverId: receiverId,
        callStatus: finalStatus,
        durationSeconds: duration,
        startedAt: _callStartTime ?? DateTime.now(),
        endedAt: _callEndTime,
      );

      if (result['success']) {
        print('✅ Historique sauvegardé');
      } else {
        print('❌ Échec sauvegarde: ${result['message']}');
      }
    } catch (e) {
      print('❌ Erreur sauvegarde: $e');
    }
  }

  void _handleReject() {
    if (_isDisposed) return;
    _callStatus = 'rejected';
    _callEndTime = DateTime.now();
    _webrtcService.rejectCall();
    _saveCallHistory();
    Navigator.pop(context);
  }

  void _handleEndCall() {
    if (_isDisposed) return;
    _callEndTime = DateTime.now();
    _webrtcService.endCall();
    _saveCallHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(height: 50),
            Column(
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.cyan.shade600,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person, size: 60, color: Colors.white),
                ),
                SizedBox(height: 20),
                Text(
                  widget.destinationName ?? 'Inconnu',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  _statusText,
                  style: TextStyle(color: Colors.white70, fontSize: 18),
                ),
                // ✅ Afficher le timer seulement si callStartTime existe
                if (_webrtcService.callState == CallState.connected &&
                    _callStartTime != null)
                  _buildCallTimer(),
              ],
            ),
            Padding(
              padding: EdgeInsets.all(40),
              child: widget.isIncoming &&
                  _webrtcService.callState == CallState.ringing
                  ? _buildIncomingCallButtons()
                  : _buildActiveCallButtons(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCallTimer() {
    return StreamBuilder(
      stream: Stream.periodic(Duration(seconds: 1)),
      builder: (context, snapshot) {
        if (_callStartTime == null) return SizedBox.shrink();

        final duration = DateTime.now().difference(_callStartTime!);
        final minutes = duration.inMinutes.toString().padLeft(2, '0');
        final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');

        return Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            '$minutes:$seconds',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      },
    );
  }

  Widget _buildIncomingCallButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildCallButton(
          icon: Icons.call_end,
          color: Colors.red,
          size: 70,
          onPressed: _handleReject,
        ),
        _buildCallButton(
          icon: Icons.call,
          color: Colors.green,
          size: 70,
          onPressed: () async {
            await _webrtcService.answerCall();
          },
        ),
      ],
    );
  }

  Widget _buildActiveCallButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildCallButton(
          icon: _isMuted ? Icons.mic_off : Icons.mic,
          color: _isMuted ? Colors.red : Colors.white,
          onPressed: () {
            setState(() {
              _isMuted = !_isMuted;
              _webrtcService.localStream?.getAudioTracks()[0].enabled =
              !_isMuted;
            });
          },
        ),
        _buildCallButton(
          icon: Icons.call_end,
          color: Colors.red,
          size: 70,
          onPressed: _handleEndCall,
        ),
        _buildCallButton(
          icon: Icons.volume_up,
          color: Colors.white,
          onPressed: () {
            // Future: Toggle speaker
          },
        ),
      ],
    );
  }

  Widget _buildCallButton({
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
        icon: Icon(icon, color: color),
        iconSize: size * 0.5,
        onPressed: onPressed,
      ),
    );
  }

  @override
  void dispose() {
    print('🗑️ CallScreen dispose()');
    _isDisposed = true;

    NotificationService().onCallEndedFromNotification = null;

    if (_webrtcService.callState != CallState.idle &&
        _webrtcService.callState != CallState.ended) {
      _callEndTime = DateTime.now();
      _callStatus = 'cancelled';
      _saveCallHistory();
      _webrtcService.endCall();
    }

    _localRenderer.dispose();
    _remoteRenderer.dispose();

    super.dispose();
  }
}
