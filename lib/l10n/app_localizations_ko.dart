// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'FLO 플레이리스트';

  @override
  String get homeIntro =>
      'music-flo.com의 차트나 플레이리스트 링크, 또는 FLO 앱에서 공유한 텍스트를 붙여 넣으세요.';

  @override
  String get linkFieldLabel => '플레이리스트 링크';

  @override
  String get linkFieldHint => 'https://www.music-flo.com/detail/chart/3550';

  @override
  String get clearTooltip => '지우기';

  @override
  String get pasteTooltip => '붙여넣기';

  @override
  String get languageTooltip => '언어';

  @override
  String get languageSystem => '시스템 설정';

  @override
  String get showTracks => '곡 보기';

  @override
  String get examplesTitle => '이런 링크도 열어 보세요';

  @override
  String get exampleBalladChart => '국내 발라드 차트';

  @override
  String get exampleFloChart => 'FLO 차트';

  @override
  String get exampleWinterPlaylist => '겨울 어쿠스틱 플레이리스트';

  @override
  String get errorEmptyLink => 'FLO 차트나 플레이리스트 링크를 붙여 넣으세요';

  @override
  String get errorInvalidLink => 'FLO 차트나 플레이리스트 링크가 아닙니다';

  @override
  String get clipboardEmpty => '클립보드가 비어 있습니다';

  @override
  String get clipboardPasteFailed => '클립보드를 읽지 못했습니다';

  @override
  String get clipboardCopyFailed => '클립보드에 복사하지 못했습니다';

  @override
  String get sharedTextHasNoLink => '공유된 텍스트에 FLO 차트나 플레이리스트 링크가 없습니다';

  @override
  String get copyLink => '링크 복사';

  @override
  String get linkCopied => '링크를 복사했습니다';

  @override
  String get openInFlo => 'FLO에서 열기';

  @override
  String get openInFloFailed => 'FLO를 열 수 없습니다';

  @override
  String get loadingPlaylist => '플레이리스트를 불러오는 중';

  @override
  String get notFoundTitle => '플레이리스트를 찾을 수 없습니다';

  @override
  String get loadErrorTitle => '플레이리스트를 불러오지 못했습니다';

  @override
  String get errorNetwork => 'FLO에 연결할 수 없습니다. 인터넷 연결을 확인하고 다시 시도하세요.';

  @override
  String get errorTimeout => 'FLO 응답이 너무 늦습니다.';

  @override
  String get errorNotFound => '존재하지 않거나 더 이상 제공되지 않는 플레이리스트입니다.';

  @override
  String get errorBadResponse => 'FLO에서 예상하지 못한 응답을 보냈습니다.';

  @override
  String get tryAnotherLink => '다른 링크 입력';

  @override
  String get tryAgain => '다시 시도';

  @override
  String refreshFailed(String reason) {
    return '새로고침 실패: $reason';
  }

  @override
  String get invalidRouteTitle => '지원하지 않는 링크';

  @override
  String get invalidRouteMessage => '이 주소는 FLO 차트나 플레이리스트가 아닙니다.';

  @override
  String get goHome => '홈으로';

  @override
  String get noTracksTitle => '곡 없음';

  @override
  String get noTracksMessage => '지금은 이 플레이리스트에 곡이 없습니다.';

  @override
  String get noResultsTitle => '검색 결과 없음';

  @override
  String noResultsMessage(String query) {
    return '\"$query\"와(과) 일치하는 곡이 없습니다.';
  }

  @override
  String get clearSearch => '검색어 지우기';

  @override
  String get chartSubtitle => 'FLO 차트';

  @override
  String get playlistSubtitle => '플레이리스트';

  @override
  String playlistBy(String creator) {
    return '$creator의 플레이리스트';
  }

  @override
  String chartPeriod(String period) {
    return '$period 재생 기준';
  }

  @override
  String playlistUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString 업데이트';
  }

  @override
  String coverOf(String name) {
    return '$name 커버';
  }

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count곡',
    );
    return '$_temp0';
  }

  @override
  String hoursShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count시간',
    );
    return '$_temp0';
  }

  @override
  String minutesShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count분',
    );
    return '$_temp0';
  }

  @override
  String minutesLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count분',
    );
    return '$_temp0';
  }

  @override
  String secondsLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count초',
    );
    return '$_temp0';
  }

  @override
  String get columnTitle => '곡';

  @override
  String get columnAlbum => '앨범';

  @override
  String get searchHint => '곡, 아티스트, 앨범 검색';

  @override
  String get sortTooltip => '정렬';

  @override
  String get sortChartOrder => '차트 순';

  @override
  String get sortOriginalOrder => '플레이리스트 순';

  @override
  String get sortTitle => '곡명';

  @override
  String get sortArtist => '아티스트';

  @override
  String get sortAlbum => '앨범';

  @override
  String get sortDuration => '재생 시간';

  @override
  String get rankNew => 'NEW';

  @override
  String get rankSameSemantics => '순위 변동 없음';

  @override
  String get rankNewSemantics => '신규 진입';

  @override
  String get rankRisingSemantics => '급상승';

  @override
  String rankUpSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count계단 상승',
    );
    return '$_temp0';
  }

  @override
  String rankDownSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count계단 하락',
    );
    return '$_temp0';
  }

  @override
  String trackPosition(int position) {
    return '$position번';
  }

  @override
  String byArtist(String artist) {
    return '$artist';
  }

  @override
  String albumSemantics(String album) {
    return '앨범 $album';
  }

  @override
  String get refreshTooltip => '새로고침';

  @override
  String chartPosition(int position) {
    return '$position위';
  }

  @override
  String get sortSwitchToAscending => '오름차순으로 정렬';

  @override
  String get sortSwitchToDescending => '내림차순으로 정렬';

  @override
  String get searchLabel => '검색';

  @override
  String get chartsTitle => '차트';

  @override
  String get chartsLoadFailed => '차트 목록을 불러오지 못했습니다';

  @override
  String get exportTooltip => '내보내기';

  @override
  String get exportCopyText => '텍스트로 복사';

  @override
  String get exportCopyMarkdown => '마크다운으로 복사';

  @override
  String get exportCsv => 'CSV로 저장';

  @override
  String get exportShare => '공유';

  @override
  String get exportCopied => '곡 목록을 복사했습니다';

  @override
  String get exportSaved => 'CSV를 저장했습니다';

  @override
  String get exportFailed => '내보내지 못했습니다';

  @override
  String get trackDetails => '곡 정보';

  @override
  String get trackAlbum => '앨범';

  @override
  String get trackArtist => '아티스트';

  @override
  String get trackDuration => '재생 시간';

  @override
  String get openTrackInFlo => 'FLO에서 곡 열기';

  @override
  String get copyTitle => '제목 복사';

  @override
  String get titleCopied => '제목을 복사했습니다';

  @override
  String get historyTitle => '최근 본 목록';

  @override
  String get favoritesTitle => '즐겨찾기';

  @override
  String get addFavorite => '즐겨찾기에 추가';

  @override
  String get removeFavorite => '즐겨찾기에서 삭제';

  @override
  String get clearHistory => '기록 지우기';

  @override
  String get removeFromHistory => '최근 목록에서 삭제';

  @override
  String chartUpdated(String time) {
    return '$time 업데이트';
  }

  @override
  String get filterNewOnly => '신곡만';

  @override
  String get moreActions => '더보기';

  @override
  String get noNewTracksMessage => '지금은 이 목록에 새로 진입한 곡이 없습니다.';

  @override
  String get showAllTracks => '전체 곡 보기';

  @override
  String get clearFilters => '검색어와 필터 지우기';

  @override
  String get historyCleared => '기록을 지웠습니다';

  @override
  String get undo => '실행 취소';

  @override
  String get exportCsvCopied => 'CSV를 클립보드에 복사했습니다';
}
