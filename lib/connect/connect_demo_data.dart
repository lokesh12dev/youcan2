import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'connect_api.dart';

/// Roles available in the isolated coaching demo.
enum DemoRole { member, trainer }

/// A synthetic identity for the demo. It is never a production account.
class DemoIdentity {
  const DemoIdentity(this.role);
  final DemoRole role;

  bool get trainer => role == DemoRole.trainer;
  String get id => trainer ? ConnectDemoStore.trainerId : ConnectDemoStore.memberId;
  String get name => ConnectDemoStore.instance.nameOf(id);
}

class DemoConversation {
  DemoConversation({required this.id, required this.clientId, required this.trainerId, required this.relationshipId});

  final String id;
  final String clientId;
  final String trainerId;
  final String relationshipId;
  final messages = <Json>[];
  final readThrough = <String, int>{};
  bool archived = false;
  bool pinned = false;
  bool muted = false;

  String peerOf(String viewerId) => viewerId == clientId ? trainerId : clientId;
}

Json _message({
  required String id,
  required String conversation,
  required String sender,
  required int sequence,
  required DateTime at,
  String kind = 'text',
  String body = '',
  Json? attachment,
  Json? payload,
  String? replyTo,
  String? replyPreview,
}) => {
  'id': id,
  'conversation': conversation,
  'sender_id': sender,
  'sequence': '$sequence',
  'kind': kind,
  'body': body,
  'created_at': at.toUtc().toIso8601String(),
  'edited_at': null,
  'deleted_at': null,
  'attachment': attachment,
  'payload': payload,
  'reactions': <Json>[],
  'reply_to': replyTo,
  'reply_preview': replyPreview,
};

/// Shared in-memory demo state.
///
/// Both demo roles read the same store, so a message sent in the member demo is
/// visible in the trainer demo (and vice versa) during one app session. Nothing
/// is written to the production Connect service or any real account.
class ConnectDemoStore {
  ConnectDemoStore._() {
    _seed();
  }

  static final instance = ConnectDemoStore._();
  static const trainerId = 'user_demo_trainer';
  static const memberId = 'user_demo_member';
  static const jordanId = 'user_demo_jordan';

  final profiles = <String, Json>{
    trainerId: {
      'id': trainerId,
      'name': 'Maya Chen',
      'trainer': true,
      'trainer_review': 'approved',
      'onboarding_preference': 'trainer',
      'photo_revision': null,
    },
    memberId: {
      'id': memberId,
      'name': 'Alex Rivera',
      'trainer': false,
      'trainer_review': 'none',
      'onboarding_preference': 'client',
      'photo_revision': null,
    },
    jordanId: {
      'id': jordanId,
      'name': 'Jordan Blake',
      'trainer': false,
      'trainer_review': 'none',
      'onboarding_preference': 'client',
      'photo_revision': null,
    },
  };

  final conversations = <DemoConversation>[];
  int _sequence = 0;

  String nameOf(String id) => profiles[id]?['name'] as String? ?? 'Demo user';

  DemoConversation conversation(String id) => conversations.firstWhere((item) => item.id == id);

  List<DemoConversation> conversationsFor(DemoIdentity identity) =>
      conversations.where((item) => item.clientId == identity.id || item.trainerId == identity.id).toList();

  void _seed() {
    final alex = DemoConversation(id: 'conv_demo_alex', clientId: memberId, trainerId: trainerId, relationshipId: 'rel_demo_alex');
    final jordan = DemoConversation(id: 'conv_demo_jordan', clientId: jordanId, trainerId: trainerId, relationshipId: 'rel_demo_jordan');
    conversations.addAll([alex, jordan]);

    final now = DateTime.now();
    void add(
      DemoConversation conversation,
      String sender,
      String body,
      Duration ago, {
      String kind = 'text',
      Json? attachment,
      Json? payload,
      String? replyTo,
      String? replyPreview,
    }) {
      final sequence = ++_sequence;
      conversation.messages.add(
        _message(
          id: 'msg_demo_$sequence',
          conversation: conversation.id,
          sender: sender,
          sequence: sequence,
          at: now.subtract(ago),
          kind: kind,
          body: body,
          attachment: attachment,
          payload: payload,
          replyTo: replyTo,
          replyPreview: replyPreview,
        ),
      );
    }

    add(alex, trainerId, 'Hi Alex! I reviewed your intake. We will start with three full-body sessions a week.', const Duration(days: 2));
    add(alex, memberId, 'That works. My knee is still sensitive on lunges.', const Duration(days: 1, hours: 20));
    add(alex, trainerId, 'Understood - I swapped lunges for split squats. Sending the plan now.', const Duration(days: 1, hours: 19));
    add(alex, trainerId, 'Plan: 3 sessions, 12 sets each, RPE 7. Check in after session one.', const Duration(days: 1, hours: 18), kind: 'workout_plan');
    add(alex, memberId, 'Will do. Quick question on protein targets?', const Duration(hours: 4));
    add(alex, trainerId, 'A palm of protein at each meal. We will adjust after the first check-in.', const Duration(hours: 3));
    add(alex, memberId, 'Perfect. One more thing - can we move Friday to the morning?', const Duration(minutes: 25));

    add(jordan, jordanId, 'My shoulder feels much better this week.', const Duration(days: 1, hours: 2));
    add(jordan, trainerId, 'Great - keep the band warm-up before pressing.', const Duration(days: 1));
    add(jordan, jordanId, 'Can we meet Friday?', const Duration(hours: 6));
    add(jordan, trainerId, 'Booked for Friday 10:00. See you then.', const Duration(hours: 5));

    // The trainer has one unread message from Alex; the member has none.
    alex.readThrough[memberId] = _sequence;
    alex.readThrough[trainerId] = _sequence - 1;
    jordan.readThrough[trainerId] = _sequence;
    jordan.readThrough[jordanId] = _sequence;
  }

  int unreadFor(DemoConversation conversation, String viewerId) {
    final through = conversation.readThrough[viewerId] ?? 0;
    return conversation.messages
        .where((row) => row['sender_id'] != viewerId && row['deleted_at'] == null && int.parse(row['sequence'] as String) > through)
        .length;
  }

  Json roomFor(DemoConversation conversation, DemoIdentity identity) {
    final peerId = conversation.peerOf(identity.id);
    final last = conversation.messages.where((row) => row['deleted_at'] == null).lastOrNull;
    return {
      'id': conversation.id,
      'relationship_id': conversation.relationshipId,
      'peer_name': nameOf(peerId),
      'peer_trainer': identity.id == conversation.clientId,
      'peer_photo_revision': null,
      'unread': unreadFor(conversation, identity.id),
      'pinned': conversation.pinned,
      'muted': conversation.muted,
      'archived': conversation.archived,
      'preview': last?['body'] as String? ?? '',
      'preview_kind': last?['kind'] ?? 'text',
      'activity_at': last?['created_at'],
      'incoming_call': null,
    };
  }

  List<Json> roomsFor(DemoIdentity identity) => [
    for (final conversation in conversationsFor(identity)) roomFor(conversation, identity),
  ];

  Json messagePage(DemoConversation conversation, DemoIdentity identity, {String? search, String? before}) {
    var rows = conversation.messages.where((row) => row['deleted_at'] == null).toList();
    if (search != null && search.trim().isNotEmpty) {
      final query = search.toLowerCase();
      rows = rows.where((row) => '${row['body']}'.toLowerCase().contains(query)).toList();
    }
    if (before != null) {
      rows = rows.where((row) => int.parse(row['sequence'] as String) < int.parse(before)).toList();
    }
    return {
      'messages': rows.reversed.toList(),
      'cursor': '$_sequence',
      'older': rows.length > 30 ? rows.first['sequence'] : null,
      'pinned_message_id': null,
      'read_through': '${conversation.readThrough[identity.id] ?? 0}',
    };
  }

  Json eventsPage(DemoConversation conversation, DemoIdentity identity, String after) {
    final peerId = conversation.peerOf(identity.id);
    return {
      'messages': conversation.messages
          .where((row) => int.parse(row['sequence'] as String) > int.parse(after))
          .toList(),
      'cursor': '$_sequence',
      'more': false,
      'pinned_message_id': null,
      'peer': {
        'read_through': '${conversation.readThrough[peerId] ?? 0}',
        'delivered_through': '${conversation.readThrough[peerId] ?? 0}',
      },
    };
  }

  Json sendMessage(DemoConversation conversation, DemoIdentity identity, Json body) {
    final kind = body['kind'] as String? ?? 'text';
    if (kind == 'read' || kind == 'delivered') {
      final through = int.tryParse('${body['through']}') ?? 0;
      final previous = conversation.readThrough[identity.id] ?? 0;
      conversation.readThrough[identity.id] = through > previous ? through : previous;
      return {};
    }
    final sequence = ++_sequence;
    String? replyPreview;
    if (body['replyTo'] case final String replyTo) {
      replyPreview = conversation.messages.where((row) => row['id'] == replyTo).firstOrNull?['body'] as String?;
    }
    final row = _message(
      id: 'msg_demo_$sequence',
      conversation: conversation.id,
      sender: identity.id,
      sequence: sequence,
      at: DateTime.now(),
      kind: kind,
      body: body['body'] as String? ?? '',
      attachment: body['attachment'] as Json?,
      payload: body['payload'] as Json?,
      replyTo: body['replyTo'] as String?,
      replyPreview: replyPreview,
    );
    conversation.messages.add(row);
    conversation.readThrough[identity.id] = sequence;
    return row;
  }
}

/// In-memory [ConnectApi] used by the isolated demo.
///
/// It answers the same request surface as the real service so the existing
/// Connect screens can run unchanged. It never contacts the network and never
/// issues a Clerk token.
class DemoConnectApi extends ConnectApi {
  DemoConnectApi(this.identity)
    : super(() async => 'demo-session', ConnectStorage('youcan.connect.demo.${identity.id}'));

  final DemoIdentity identity;
  final _store = ConnectDemoStore.instance;
  int _appointment = 0;

  @override
  Future<WebSocketChannel> socket() async =>
      throw const ConnectException('Realtime updates are not part of the demo. Pull to refresh.');

  @override
  Future<Uint8List> image(String path) async =>
      throw const ConnectException('Images are not part of the demo.');

  @override
  Future<void> uploadPhoto(Uint8List bytes) async =>
      throw const ConnectException('Photo upload is not part of the demo.');

  @override
  Future<Json> upload(
    String conversation,
    String id,
    String filename,
    int bytes,
    Stream<List<int>> stream,
    void Function(double) progress,
    Future<void> abort,
  ) async =>
      throw const ConnectException('Attachments are not part of the demo.');

  @override
  Future<dynamic> request(String method, String path, {Json? body, Map<String, String>? query}) async {
    final parts = path.split('/').where((part) => part.isNotEmpty).toList();
    final me = identity;
    final store = _store;

    if (path == '/me' && method == 'GET') return store.profiles[me.id];
    if (path == '/me' && method == 'PUT') {
      final profile = store.profiles[me.id]!;
      if (body?['name'] is String) profile['name'] = body!['name'];
      return profile;
    }
    if (path == '/me/photo' && method == 'DELETE') {
      store.profiles[me.id]!['photo_revision'] = null;
      return null;
    }
    if (path == '/conversations' && method == 'GET') return store.roomsFor(me);
    if (path == '/push' && method == 'GET') return <Json>[];
    if (path == '/relationships' && method == 'GET') {
      return [
        for (final conversation in store.conversationsFor(me))
          {
            ...store.roomFor(conversation, me),
            'conversation_id': conversation.id,
            'ended_at': null,
          },
      ];
    }
    if (path == '/invitations' && method == 'GET') {
      return [
        {
          'id': 'invite_demo_1',
          'expires_at': DateTime.now().add(const Duration(hours: 47)).toUtc().toIso8601String(),
        },
      ];
    }
    if (path == '/invitations' && method == 'POST') {
      return {'code': 'DEMO-CLIENT-4821'};
    }
    if (parts.length == 2 && parts[0] == 'invitations' && method == 'DELETE') return null;
    if (path == '/trainer' && method == 'GET') {
      return {
        'active_clients': 2,
        'pending_invitations': 1,
        'bio': 'Strength and mobility coach. I build sustainable programs around your schedule, injuries and goals.',
        'qualifications': 'Certified Personal Trainer (CPT) · Corrective Exercise Specialist',
        'certifications': 'CPT, CES',
        'experience': '8 years of online and in-person coaching',
        'specialties': 'Strength foundations, return to training, mobility',
        'languages': 'English, Mandarin',
        'availability': 'Weekdays 07:00-19:00',
        'working_hours': 'Monday to Friday, 07:00-19:00 IST',
      };
    }
    if (path == '/trainer' && method == 'PUT') return null;
    if (path == '/trainer/application' && method == 'POST') return null;
    if (path == '/trainer/work' && method == 'GET') {
      final alex = store.conversation('conv_demo_alex');
      final workout = alex.messages.where((row) => row['kind'] == 'workout_plan').firstOrNull;
      final question = alex.messages.where((row) => row['sender_id'] == ConnectDemoStore.memberId).lastOrNull;
      return {
        'to_confirm': 1,
        'upcoming': 2,
        'work': [
          {
            'category': 'form',
            'title': 'Squat form check',
            'peer_name': 'Alex Rivera',
            'conversation_id': alex.id,
            'message_id': question?['id'],
            'total': 1,
          },
          {
            'category': 'check_ins',
            'title': 'Week 1 check-in',
            'peer_name': 'Alex Rivera',
            'conversation_id': alex.id,
            'message_id': question?['id'],
            'total': 1,
          },
          {
            'category': 'workouts',
            'title': 'Full-body plan delivered',
            'peer_name': 'Alex Rivera',
            'conversation_id': alex.id,
            'message_id': workout?['id'],
            'total': 1,
          },
          {
            'category': 'nutrition',
            'title': 'Protein target question',
            'peer_name': 'Alex Rivera',
            'conversation_id': alex.id,
            'message_id': question?['id'],
            'total': 1,
          },
        ],
      };
    }
    if (path == '/trainer/availability' && method == 'GET') {
      return {
        'timezone': 'Asia/Kolkata',
        'windows': [
          for (final weekday in [1, 2, 3, 4, 5])
            {'weekday': weekday, 'start': 420, 'end': 1140},
        ],
        'exceptions': <String>[],
        'appointment_minutes': 45,
        'appointment_buffer': 10,
      };
    }
    if (path == '/trainer/availability' && method == 'PUT') return body;
    if (path == '/appointments' && method == 'GET') {
      final now = DateTime.now();
      final conversation = query?['conversation'];
      return [
        for (final (id, client, offset) in [
          ('apt_demo_1', 'Alex Rivera', const Duration(days: 1, hours: 2)),
          ('apt_demo_2', 'Jordan Blake', const Duration(days: 2, hours: 4)),
        ])
          {
            'id': id,
            'conversation_id': conversation ?? 'conv_demo_alex',
            'peer_name': client,
            'starts_at': now.add(offset).toUtc().toIso8601String(),
            'ends_at': now.add(offset).add(const Duration(minutes: 45)).toUtc().toIso8601String(),
            'status': 'confirmed',
            'mine': true,
          },
      ];
    }
    if (path == '/appointments' && method == 'POST') {
      final id = 'apt_demo_new_${++_appointment}';
      return {
        'id': id,
        'conversation_id': body?['conversation'],
        'peer_name': conversationPeer(body?['conversation'] as String?),
        'starts_at': body?['starts_at'],
        'ends_at': body?['ends_at'] ?? body?['starts_at'],
        'status': 'requested',
        'mine': true,
      };
    }

    if (parts.length >= 2 && parts[0] == 'conversations') {
      final conversation = store.conversations.where((item) => item.id == parts[1]).firstOrNull;
      if (conversation == null) throw const ConnectException('Demo conversation not found.', 404);
      if (parts.length == 2 && method == 'PATCH') {
        conversation.archived = body?['archived'] as bool? ?? conversation.archived;
        conversation.pinned = body?['pinned'] as bool? ?? conversation.pinned;
        conversation.muted = body?['muted'] as bool? ?? conversation.muted;
        return store.roomFor(conversation, me);
      }
      if (parts.length == 3 && parts[2] == 'messages' && method == 'GET') {
        return store.messagePage(conversation, me, search: query?['search'], before: query?['before']);
      }
      if (parts.length == 3 && parts[2] == 'messages' && method == 'POST') {
        return store.sendMessage(conversation, me, body ?? {});
      }
      if (parts.length == 3 && parts[2] == 'events' && method == 'GET') {
        return store.eventsPage(conversation, me, query?['after'] ?? '0');
      }
      if (parts.length == 3 && parts[2] == 'receipts' && method == 'POST') {
        return store.sendMessage(conversation, me, body ?? {});
      }
      if (parts.length == 4 && parts[2] == 'messages' && method == 'GET') {
        return conversation.messages.where((row) => row['id'] == parts[3]).firstOrNull ??
            (throw const ConnectException('Demo message not found.', 404));
      }
      if (parts.length == 5 && parts[2] == 'messages' && method == 'POST') {
        final row = conversation.messages.where((item) => item['id'] == parts[3]).firstOrNull;
        if (row == null) throw const ConnectException('Demo message not found.', 404);
        switch (parts[4]) {
          case 'edit':
            row['body'] = body?['body'] ?? row['body'];
            row['edited_at'] = DateTime.now().toUtc().toIso8601String();
          case 'react':
            final reactions = (row['reactions'] as List).cast<Json>()
              ..removeWhere((reaction) => reaction['user_id'] == me.id);
            final emoji = body?['emoji'] as String?;
            if (emoji != null && emoji.isNotEmpty) reactions.add({'user_id': me.id, 'emoji': emoji});
          case 'delete':
            row['deleted_at'] = DateTime.now().toUtc().toIso8601String();
            row['body'] = '';
          case 'hide':
            row['hidden'] = true;
          default:
            return {};
        }
        return row;
      }
    }

    throw ConnectException('The demo does not provide $method $path.', 404);
  }

  String conversationPeer(String? conversationId) {
    final conversation = _store.conversations.where((item) => item.id == conversationId).firstOrNull;
    if (conversation == null) return ConnectDemoStore.trainerId;
    return conversation.peerOf(identity.id);
  }
}
