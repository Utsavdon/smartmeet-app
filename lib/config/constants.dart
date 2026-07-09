/// App-wide constants that aren't environment-specific (those live in
/// `app_config.dart` / `.env`).
class AppConstants {
  AppConstants._();

  static const String appName = 'SmartMeet';

  // Must match backend/src/config/constants.js's ALLOWED_REACTIONS — the
  // server silently drops anything outside this whitelist.
  static const List<String> allowedReactions = ['👍', '👏', '❤️', '😂', '😮', '🎉'];

  // Secure storage keys.
  static const String keyAccessToken = 'smartmeet_access_token';
  static const String keyRefreshToken = 'smartmeet_refresh_token';
  static const String keyUserId = 'smartmeet_user_id';
  static const String keyUserDisplayName = 'smartmeet_user_display_name';
  static const String keyUserEmail = 'smartmeet_user_email';
  static const String keyThemeMode = 'smartmeet_theme_mode';
  static const String keyLastRoomId = 'smartmeet_last_room_id';

  // WebRTC.
  //
  // STUN alone lets two peers discover their public IP/port, but many
  // real-world NATs (symmetric NAT, carrier-grade NAT, restrictive
  // corporate firewalls) still can't establish a direct path even with
  // that — the connection has to be relayed through a TURN server instead.
  // The turn: entries below are the Open Relay Project's free public TURN
  // service (https://www.metered.ca/tools/openrelay/) — fine for
  // development/testing, but it's a shared, rate-limited, no-SLA service.
  // Before any real deployment, replace these with a dedicated TURN server
  // (e.g. self-hosted coturn) with per-session short-lived credentials —
  // see the repo's top-level IMPROVEMENTS.md.
  //
  // NOTE (verified 2026-07-09): openrelay.metered.ca:443 currently refuses
  // connections (ECONNREFUSED) — removed rather than left in as dead
  // weight. Only port 80 was confirmed reachable at that time; if TURN
  // connectivity is still unreliable, this free service may have degraded
  // further and should be swapped for a verified-live alternative or a
  // self-hosted one.
  static const List<Map<String, dynamic>> iceServers = [
    {
      'urls': ['stun:stun.l.google.com:19302'],
    },
    {
      'urls': ['turn:openrelay.metered.ca:80'],
      'username': 'openrelayproject',
      'credential': 'openrelayproject',
    },
    {
      'urls': ['turn:openrelay.metered.ca:80?transport=tcp'],
      'username': 'openrelayproject',
      'credential': 'openrelayproject',
    },
  ];

  static const int defaultMaxParticipants = 12;

  // Socket.io.
  static const Duration socketConnectTimeout = Duration(seconds: 10);

  // Deep link.
  static const String deepLinkScheme = 'smartmeet';
  static const String deepLinkHost = 'room';

  // Pagination.
  static const int roomsPageSize = 20;
  static const int recordingsPageSize = 20;
}

/// Access-type options for room creation, mirroring the backend's
/// `access_type` enum (public/private/password).
enum RoomAccessType { public, private, password }

extension RoomAccessTypeX on RoomAccessType {
  String get apiValue => name;

  static RoomAccessType fromApiValue(String? value) {
    switch (value) {
      case 'private':
        return RoomAccessType.private;
      case 'password':
        return RoomAccessType.password;
      case 'public':
      default:
        return RoomAccessType.public;
    }
  }

  String get label => switch (this) {
        RoomAccessType.public => 'Public',
        RoomAccessType.private => 'Private',
        RoomAccessType.password => 'Password protected',
      };
}

/// Room roles, mirroring the backend's `RoomParticipant.role` enum.
enum ParticipantRole { host, moderator, participant }

extension ParticipantRoleX on ParticipantRole {
  static ParticipantRole fromApiValue(String? value) {
    switch (value) {
      case 'host':
        return ParticipantRole.host;
      case 'moderator':
        return ParticipantRole.moderator;
      case 'participant':
      default:
        return ParticipantRole.participant;
    }
  }

  String get label => switch (this) {
        ParticipantRole.host => 'Host',
        ParticipantRole.moderator => 'Moderator',
        ParticipantRole.participant => 'Participant',
      };
}
