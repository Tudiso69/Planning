import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'notification_service.dart';

enum CallState { idle, connecting, ringing, connected, ended }

class WebRTCService {
  static final WebRTCService _instance = WebRTCService._internal();
  factory WebRTCService() => _instance;
  WebRTCService._internal();

  final NotificationService notificationService = NotificationService();

  IO.Socket? _socket;
  RTCPeerConnection? peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  CallState _callState = CallState.idle;
  String? currentCallUserId;
  Map<String, dynamic>? currentUser;
  bool _isEnding = false;

  Set<int> _onlineUserIds = {};

  Function(CallState)? onCallStateChanged;
  Function(MediaStream)? onRemoteStream;
  Function(String fromId, String fromName, String fromNumber)? onIncomingCall;
  Function(Set<int>)? onOnlineUsersChanged;

  bool get isConnected => _socket?.connected ?? false;
  CallState get callState => _callState;
  MediaStream? get localStream => _localStream;
  MediaStream? get remoteStream => _remoteStream;
  Set<int> get onlineUserIds => _onlineUserIds;
  IO.Socket? get socket => _socket;

  final Map<String, dynamic> iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
    ]
  };

  final Map<String, dynamic> constraints = {
    'mandatory': {},
    'optional': [
      {'DtlsSrtpKeyAgreement': true},
    ],
  };

  final Map<String, dynamic> mediaConstraints = {
    'audio': true,
    'video': false,
  };

  Map<String, dynamic>? incomingOffer;

  Future<void> connect({
    required String serverUrl,
    required Map<String, dynamic> user,
    String? token,
  }) async {
    print('🔌 CONNEXION WEBRTC');
    print('📡 URL: $serverUrl');
    print('👤 User: ${user['id']} - ${user['nom']}');

    currentUser = user;

    _socket = IO.io(serverUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': true,
      'reconnectionAttempts': 5,
      'reconnectionDelay': 2000,
    });

    _socket!.connect();

    _socket!.on('connect', (_) {
      print('✅ Socket connecté !');
      print('🆔 Socket ID: ${_socket!.id}');
      _socket!.emit('register', {
        'userId': user['id'],
        'token': token,
      });
    });

    _socket!.on('disconnect', (_) {
      print('❌ Socket déconnecté');
      _onlineUserIds.clear();
      notifyOnlineUsersChanged();
    });

    _socket!.on('connect_error', (error) {
      print('❌ Erreur connexion: $error');
    });

    _socket!.on('registered', (data) {
      print('✅ Enregistrement confirmé: $data');
    });

    _socket!.on('users_status_update', (data) {
      print('📡 BROADCAST STATUT REÇU');
      print('📦 Data complète: $data');

      try {
        if (data == null) {
          print('⚠️ Data est null');
          return;
        }

        if (data is Map) {
          final onlineIdsData = data['onlineUserIds'];
          print('👥 onlineUserIds dans data: $onlineIdsData');

          if (onlineIdsData == null) {
            print('⚠️ onlineUserIds est null');
            return;
          }

          final List<int> newOnlineIds = [];
          if (onlineIdsData is List) {
            for (var id in onlineIdsData) {
              if (id is int) {
                newOnlineIds.add(id);
              } else if (id is String) {
                newOnlineIds.add(int.parse(id));
              } else {
                newOnlineIds.add(int.parse(id.toString()));
              }
            }
          }

          _onlineUserIds = newOnlineIds.toSet();
          print('✅ ${_onlineUserIds.length} users en ligne mis à jour');
          print('📋 Liste des IDs: $_onlineUserIds');

          notifyOnlineUsersChanged();
        } else {
          print('⚠️ Data n\'est pas une Map: ${data.runtimeType}');
        }
      } catch (e, stackTrace) {
        print('❌ Erreur parsing users online: $e');
        print('Stack trace: $stackTrace');
      }
    });

    _socket!.on('incoming_call', (data) async {
      print('📞 Appel entrant de ${data['fromName']}');
      currentCallUserId = data['from'].toString();
      updateCallState(CallState.ringing);
      incomingOffer = data['offer'];

      await notificationService.showIncomingCallNotification(
        callerId: data['from'].toString(),
        callerName: data['fromName'],
        callerNumber: data['fromNumber'],
      );

      if (onIncomingCall != null) {
        onIncomingCall!(
          data['from'].toString(),
          data['fromName'],
          data['fromNumber'],
        );
      }
    });

    _socket!.on('call_answered', (data) async {
      print('✅ Appel accepté');
      await handleAnswer(data['answer']);
    });

    _socket!.on('call_rejected', (_) {
      print('❌ Appel rejeté');
      endCall();
    });

    _socket!.on('call_ended', (_) {
      print('📴 Appel terminé par l\'autre partie');
      endCall();
    });

    _socket!.on('ice_candidate', (data) {
      addIceCandidate(data['candidate']);
    });

    _socket!.on('call_failed', (data) {
      print('⚠️ Échec appel: ${data['message']}');
      endCall();
    });
  }

  void notifyOnlineUsersChanged() {
    if (onOnlineUsersChanged != null) {
      print('🔔 Notification des listeners...');
      onOnlineUsersChanged!(_onlineUserIds);
      print('✅ Listeners notifiés');
    } else {
      print('⚠️ Aucun listener enregistré');
    }
  }

  bool isUserOnline(int userId) {
    final isOnline = _onlineUserIds.contains(userId);
    print('🔍 User $userId en ligne ? $isOnline');
    return isOnline;
  }

  Future<void> makeCall(String toUserId) async {
    if (!isConnected) {
      throw Exception('Non connecté au serveur');
    }

    print('📞 Appel vers $toUserId');
    currentCallUserId = toUserId;
    updateCallState(CallState.connecting);

    await _createPeerConnection();

    RTCSessionDescription offer = await peerConnection!.createOffer();
    await peerConnection!.setLocalDescription(offer);

    _socket!.emit('call', {
      'to': toUserId,
      'offer': offer.toMap(),
      'callerInfo': {
        'id': currentUser!['id'],
        'numero': currentUser!['numero'],
        'nom': '${currentUser!['nom']} ${currentUser!['prenom'] ?? ''}'.trim(),
      },
    });
  }

  Future<void> answerCall() async {
    if (incomingOffer == null) {
      throw Exception('Aucun appel entrant');
    }

    notificationService.cancelCallNotification();
    print('📞 Acceptation de l\'appel...');

    updateCallState(CallState.connecting);

    await _createPeerConnection();

    print('🔄 Réception de l\'offre...');
    await peerConnection!.setRemoteDescription(
      RTCSessionDescription(
        incomingOffer!['sdp'],
        incomingOffer!['type'],
      ),
    );

    print('📤 Création de la réponse...');
    RTCSessionDescription answer = await peerConnection!.createAnswer();
    await peerConnection!.setLocalDescription(answer);

    print('📡 Envoi de la réponse au serveur...');
    _socket!.emit('answer', {
      'to': currentCallUserId,
      'answer': answer.toMap(),
    });

    incomingOffer = null;
    print('✅ Appel accepté avec succès');
  }

  void rejectCall() {
    print('❌ Rejet de l\'appel');
    notificationService.cancelCallNotification();
    _socket!.emit('reject', {'to': currentCallUserId});
    currentCallUserId = null;
    incomingOffer = null;
    updateCallState(CallState.idle);
  }

  void endCall() {
    if (_isEnding) {
      print('⚠️ endCall() déjà en cours, ignoré');
      return;
    }

    _isEnding = true;
    print('🔴 Fin de l\'appel...');

    if (currentCallUserId != null) {
      _socket!.emit('end_call', {'to': currentCallUserId});
    }

    _endCall();
  }

  void _endCall() {
    print('🧹 Nettoyage des ressources WebRTC...');

    if (_localStream != null) {
      _localStream!.getTracks().forEach((track) => track.stop());
      _localStream!.dispose();
      _localStream = null;
    }

    if (_remoteStream != null) {
      _remoteStream!.getTracks().forEach((track) => track.stop());
      _remoteStream!.dispose();
      _remoteStream = null;
    }

    if (peerConnection != null) {
      peerConnection!.close();
      peerConnection!.dispose();
      peerConnection = null;
    }

    currentCallUserId = null;
    incomingOffer = null;

    updateCallState(CallState.ended);

    Future.delayed(Duration(seconds: 1), () {
      updateCallState(CallState.idle);
      _isEnding = false;
      print('✅ Nettoyage terminé, prêt pour un nouvel appel');
    });
  }

  Future<void> _createPeerConnection() async {
    if (peerConnection != null) {
      print('⚠️ Une peer connection existe déjà, nettoyage...');
      await peerConnection!.close();
      peerConnection!.dispose();
      peerConnection = null;
    }

    if (_localStream != null) {
      print('⚠️ Un stream local existe déjà, nettoyage...');
      _localStream!.getTracks().forEach((track) => track.stop());
      _localStream!.dispose();
      _localStream = null;
    }

    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      throw Exception('Permission microphone non accordée');
    }

    print('🎤 Création du nouveau stream audio...');
    _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);

    // ✅ DEBUG : Vérifier que le micro fonctionne
    _localStream!.getAudioTracks().forEach((track) {
      print('🎤 DEBUG Audio local:');
      print('   ID: ${track.id}');
      print('   Kind: ${track.kind}');
      print('   Enabled: ${track.enabled}');
    });

    print('📡 Création de la nouvelle peer connection...');
    peerConnection = await createPeerConnection(iceServers, constraints);

    // ✅ Ajouter les tracks correctement
    print('➕ Ajout des tracks audio locaux...');
    _localStream!.getTracks().forEach((track) {
      print('   Track: ${track.kind}, enabled: ${track.enabled}');
      peerConnection!.addTrack(track, _localStream!);
    });

    peerConnection!.onIceCandidate = (RTCIceCandidate? candidate) {
      if (candidate != null) {
        _socket!.emit('ice_candidate', {
          'to': currentCallUserId,
          'candidate': candidate.toMap(),
        });
      }
    };

    // ✅ Améliorer la gestion du track distant
    peerConnection!.onTrack = (RTCTrackEvent event) {
      print('🔊 Track distant reçu: ${event.track.kind}');

      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];

        print('   Stream distant: ${_remoteStream!.id}');
        print('   Audio tracks: ${_remoteStream!.getAudioTracks().length}');

        // ✅ S'assurer que les tracks audio sont activés
        _remoteStream!.getAudioTracks().forEach((track) {
          track.enabled = true;
          print('   ✅ Track audio activé: ${track.id}');
        });

        if (onRemoteStream != null) {
          onRemoteStream!(_remoteStream!);
        }

        updateCallState(CallState.connected);
      }
    };

    peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
      print('🔌 État connexion: $state');

      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        updateCallState(CallState.connected);
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        endCall();
      }
    };
  }

  Future<void> handleAnswer(Map<String, dynamic> answer) async {
    await peerConnection?.setRemoteDescription(
      RTCSessionDescription(answer['sdp'], answer['type']),
    );
  }

  void addIceCandidate(Map<String, dynamic> candidateMap) {
    RTCIceCandidate candidate = RTCIceCandidate(
      candidateMap['candidate'],
      candidateMap['sdpMid'],
      candidateMap['sdpMLineIndex'],
    );
    peerConnection?.addCandidate(candidate);
  }

  void updateCallState(CallState newState) {
    _callState = newState;
    if (onCallStateChanged != null) {
      onCallStateChanged!(newState);
    }
  }

  void dispose() {
    print('🗑️ Dispose WebRTCService');
    endCall();
    _socket?.disconnect();
    _socket?.dispose();
    _onlineUserIds.clear();
  }
}
