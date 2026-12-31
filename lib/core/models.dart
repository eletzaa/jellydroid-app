/// Film, series, episode or collection from Jellyfin, plus titles from Seerr that are still missing in the library.
class Media {
  Media({
    required this.id,
    required this.type,
    required this.name,
    this.seriesName,
    this.seriesId,
    this.seasonId,
    this.season,
    this.episode,
    this.year,
    this.overview,
    this.runtime = Duration.zero,
    this.position = Duration.zero,
    this.played = false,
    this.favorite = false,
    this.rating,
    this.fsk,
    this.genres = const [],
    this.people = const [],
    this.trailer,
    this.image,
    this.backdrop,
    this.tmdb,
    this.seerr,
    this.requestStatus,
    this.jellyfinId,
    this.childCount,
    this.service,
    this.seasons = const [],
  });

  final String id, type, name;
  final String? seriesName, seriesId, seasonId;
  final int? season, episode, year;
  final String? overview;
  final Duration runtime;
  Duration position;
  bool played, favorite;
  final double? rating;
  final String? fsk;
  final List<String> genres;
  final List<Person> people;
  final String? trailer, image, backdrop, tmdb;

  /// Only for Seerr titles: 1 unknown, 2 requested, 3 in progress, 4 partial, 5 available.
  int? seerr;

  /// Own request: 1 waiting for approval, 2 approved, 3 declined.
  int? requestStatus;
  final String? jellyfinId;
  final int? childCount;

  /// Streaming service that has the title in its subscription.
  final String? service;
  final List<SeerrSeason> seasons;

  bool get isSeerr => seerr != null;

  /// From Seerr, but already in the library.
  bool get inLibrary => !isSeerr || (jellyfinId != null && seerr! >= 4);
  bool get isEpisode => type == 'Episode';
  bool get isSeries => type == 'Series' || type == 'Episode';
  String get title => seriesName ?? name;
  String? get label => season != null && episode != null && isEpisode ? 'S$season · F$episode' : null;
  double get progress => runtime.inSeconds == 0 ? 0 : (position.inSeconds / runtime.inSeconds).clamp(0, 1).toDouble();
  int get restMin => ((runtime - position).inSeconds / 60).ceil();

  String? get statusLabel => switch (seerr) {
        null => null,
        >= 5 => 'Verfügbar',
        4 => 'Teilweise verfügbar',
        _ when requestStatus == 3 => 'Abgelehnt',
        3 => 'Wird geladen',
        2 => 'Angefragt',
        _ when requestStatus == 1 => 'Angefragt',
        _ => null,
      };

  String get subtitle {
    if (isEpisode) return [label, name].whereType<String>().join(' · ');
    return [
      if (isSeerr && !inLibrary) statusLabel,
      if (year != null) '$year',
      if (runtime.inMinutes > 0 && type == 'Movie') '${runtime.inMinutes} Min',
      genres.firstOrNull,
    ].whereType<String>().join(' · ');
  }

  String get kind => [isSeries ? 'Serie' : 'Film', if (year != null) '$year'].join(' · ');

  Map<String, dynamic> toJson() => {
        'id': id, 'type': type, 'name': name, 'seriesName': seriesName, 'seriesId': seriesId, 'seasonId': seasonId,
        'season': season, 'episode': episode, 'year': year, 'overview': overview, 'runtime': runtime.inMilliseconds,
        'position': position.inMilliseconds, 'played': played, 'rating': rating, 'fsk': fsk, 'genres': genres,
        'image': image, 'backdrop': backdrop, 'tmdb': tmdb,
      };

  static Media fromJson(Map<String, dynamic> j) => Media(
        id: j['id'], type: j['type'], name: j['name'], seriesName: j['seriesName'], seriesId: j['seriesId'], seasonId: j['seasonId'],
        season: j['season'], episode: j['episode'], year: j['year'], overview: j['overview'],
        runtime: Duration(milliseconds: j['runtime'] ?? 0), position: Duration(milliseconds: j['position'] ?? 0), played: j['played'] ?? false,
        rating: (j['rating'] as num?)?.toDouble(), fsk: j['fsk'], genres: List<String>.from(j['genres'] ?? []),
        image: j['image'], backdrop: j['backdrop'], tmdb: j['tmdb'],
      );
}

class Person {
  const Person(this.name, this.role, this.image);
  final String name;
  final String? role, image;
}

class SeerrSeason {
  SeerrSeason(this.number, this.episodes, this.status);
  final int number, episodes;

  /// Same as [Media.seerr].
  final int status;
}

class Track {
  const Track({required this.index, required this.label, required this.codec, this.language, this.channels = 0, this.isDefault = false, this.forced = false, this.external = false});
  final int index, channels;
  final String label, codec;
  final String? language;
  final bool isDefault, forced, external;

  static const _image = {'pgssub', 'pgs', 'dvdsub', 'dvbsub', 'vobsub', 'hdmv_pgs_subtitle', 'dvd_subtitle'};
  bool get isImage => _image.contains(codec);
}

class Trickplay {
  const Trickplay(this.width, this.height, this.cols, this.rows, this.count, this.interval);
  final int width, height, cols, rows, count;
  final Duration interval;
}

class Segment {
  const Segment(this.start, this.end);
  final Duration start, end;
  bool contains(Duration p) => p >= start && p < end - const Duration(seconds: 1);
}

/// Answer of PlaybackInfo: how to stream and which tracks there are.
class Source {
  Source({
    required this.id, required this.url, required this.direct, this.session, this.container = '', this.size = 0, this.bitrate = 0,
    this.width = 0, this.height = 0, this.video = '', this.range, this.audio = const [], this.subs = const [], this.defaultAudio = -1, this.defaultSub = -1, this.hls = false,
  });
  final String id, url, container, video;
  final String? session, range;
  final bool direct, hls;
  final int size, bitrate, width, height, defaultAudio, defaultSub;
  final List<Track> audio, subs;

  String get resolution => width >= 3200 || height >= 1800 ? '4K' : width >= 1800 || height >= 1000 ? '1080p' : width >= 1200 || height >= 700 ? '720p' : width > 0 ? 'SD' : '';
}

String clock(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds, h = s ~/ 3600, m = s ~/ 60 % 60;
  final ss = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

String gigabytes(num bytes) => bytes >= 1e8 ? '${(bytes / 1e9).toStringAsFixed(1).replaceAll('.', ',')} GB' : '${(bytes / 1e6).round()} MB';
