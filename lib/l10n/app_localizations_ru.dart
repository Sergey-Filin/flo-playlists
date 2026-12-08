// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Плейлисты FLO';

  @override
  String get homeIntro =>
      'Вставьте ссылку на чарт или плейлист с music-flo.com или текст, которым поделились из приложения FLO.';

  @override
  String get linkFieldLabel => 'Ссылка на плейлист';

  @override
  String get linkFieldHint => 'https://www.music-flo.com/detail/chart/3550';

  @override
  String get clearTooltip => 'Очистить';

  @override
  String get pasteTooltip => 'Вставить';

  @override
  String get languageTooltip => 'Язык';

  @override
  String get languageSystem => 'Как в системе';

  @override
  String get showTracks => 'Показать треки';

  @override
  String get examplesTitle => 'Или откройте пример';

  @override
  String get exampleBalladChart => 'Чарт корейских баллад';

  @override
  String get exampleFloChart => 'Чарт FLO';

  @override
  String get exampleWinterPlaylist => 'Зимний акустический плейлист';

  @override
  String get errorEmptyLink => 'Вставьте ссылку на чарт или плейлист FLO';

  @override
  String get errorInvalidLink => 'Это не ссылка на чарт или плейлист FLO';

  @override
  String get clipboardEmpty => 'Буфер обмена пуст';

  @override
  String get clipboardPasteFailed => 'Не удалось прочитать буфер обмена';

  @override
  String get clipboardCopyFailed => 'Не удалось скопировать в буфер обмена';

  @override
  String get sharedTextHasNoLink =>
      'В присланном тексте нет ссылки на чарт или плейлист FLO';

  @override
  String get copyLink => 'Копировать ссылку';

  @override
  String get linkCopied => 'Ссылка скопирована';

  @override
  String get openInFlo => 'Открыть в FLO';

  @override
  String get openInFloFailed => 'Не удалось открыть FLO';

  @override
  String get loadingPlaylist => 'Загрузка плейлиста';

  @override
  String get notFoundTitle => 'Плейлист не найден';

  @override
  String get loadErrorTitle => 'Не удалось загрузить плейлист';

  @override
  String get errorNetwork =>
      'Нет связи с FLO. Проверьте подключение и попробуйте снова.';

  @override
  String get errorTimeout => 'FLO слишком долго не отвечает.';

  @override
  String get errorNotFound => 'Такого плейлиста нет или он больше недоступен.';

  @override
  String get errorBadResponse => 'FLO прислал неожиданный ответ.';

  @override
  String get tryAnotherLink => 'Другая ссылка';

  @override
  String get tryAgain => 'Повторить';

  @override
  String refreshFailed(String reason) {
    return 'Не удалось обновить: $reason';
  }

  @override
  String get invalidRouteTitle => 'Ссылка не поддерживается';

  @override
  String get invalidRouteMessage =>
      'Этот адрес не ведёт на чарт или плейлист FLO.';

  @override
  String get goHome => 'На главную';

  @override
  String get noTracksTitle => 'Нет треков';

  @override
  String get noTracksMessage => 'Сейчас в этом плейлисте пусто.';

  @override
  String get noResultsTitle => 'Ничего не найдено';

  @override
  String noResultsMessage(String query) {
    return 'По запросу \"$query\" ничего нет.';
  }

  @override
  String get clearSearch => 'Сбросить поиск';

  @override
  String get chartSubtitle => 'Чарт FLO';

  @override
  String get playlistSubtitle => 'Плейлист';

  @override
  String playlistBy(String creator) {
    return 'Плейлист от $creator';
  }

  @override
  String chartPeriod(String period) {
    return 'По прослушиваниям за $period';
  }

  @override
  String playlistUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Обновлён $dateString';
  }

  @override
  String coverOf(String name) {
    return 'Обложка: $name';
  }

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count трека',
      many: '$count треков',
      few: '$count трека',
      one: '$count трек',
    );
    return '$_temp0';
  }

  @override
  String hoursShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ч',
      many: '$count ч',
      few: '$count ч',
      one: '$count ч',
    );
    return '$_temp0';
  }

  @override
  String minutesShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мин',
      many: '$count мин',
      few: '$count мин',
      one: '$count мин',
    );
    return '$_temp0';
  }

  @override
  String minutesLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count минуты',
      many: '$count минут',
      few: '$count минуты',
      one: '$count минута',
    );
    return '$_temp0';
  }

  @override
  String secondsLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count секунды',
      many: '$count секунд',
      few: '$count секунды',
      one: '$count секунда',
    );
    return '$_temp0';
  }

  @override
  String get columnTitle => 'НАЗВАНИЕ';

  @override
  String get columnAlbum => 'АЛЬБОМ';

  @override
  String get searchHint => 'Поиск по названию, артисту, альбому';

  @override
  String get sortTooltip => 'Сортировка';

  @override
  String get sortChartOrder => 'Как в чарте';

  @override
  String get sortOriginalOrder => 'Как в плейлисте';

  @override
  String get sortTitle => 'Название';

  @override
  String get sortArtist => 'Артист';

  @override
  String get sortAlbum => 'Альбом';

  @override
  String get sortDuration => 'Длительность';

  @override
  String get rankNew => 'NEW';

  @override
  String get rankSameSemantics => 'позиция не изменилась';

  @override
  String get rankNewSemantics => 'новинка в чарте';

  @override
  String get rankRisingSemantics => 'резкий взлёт';

  @override
  String rankUpSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'вверх на $count позиции',
      many: 'вверх на $count позиций',
      few: 'вверх на $count позиции',
      one: 'вверх на $count позицию',
    );
    return '$_temp0';
  }

  @override
  String rankDownSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'вниз на $count позиции',
      many: 'вниз на $count позиций',
      few: 'вниз на $count позиции',
      one: 'вниз на $count позицию',
    );
    return '$_temp0';
  }

  @override
  String trackPosition(int position) {
    return 'Номер $position';
  }

  @override
  String byArtist(String artist) {
    return 'исполнитель $artist';
  }

  @override
  String albumSemantics(String album) {
    return 'альбом $album';
  }

  @override
  String get refreshTooltip => 'Обновить';

  @override
  String chartPosition(int position) {
    return 'Место $position';
  }

  @override
  String get sortSwitchToAscending => 'Сортировать по возрастанию';

  @override
  String get sortSwitchToDescending => 'Сортировать по убыванию';

  @override
  String get searchLabel => 'Поиск';

  @override
  String get chartsTitle => 'Чарты';

  @override
  String get chartsLoadFailed => 'Не удалось загрузить список чартов';

  @override
  String get exportTooltip => 'Экспорт';

  @override
  String get exportCopyText => 'Скопировать текстом';

  @override
  String get exportCopyMarkdown => 'Скопировать в Markdown';

  @override
  String get exportCsv => 'Сохранить в CSV';

  @override
  String get exportShare => 'Поделиться';

  @override
  String get exportCopied => 'Список треков скопирован';

  @override
  String get exportSaved => 'CSV сохранён';

  @override
  String get exportFailed => 'Не удалось экспортировать';

  @override
  String get trackDetails => 'О треке';

  @override
  String get trackAlbum => 'Альбом';

  @override
  String get trackArtist => 'Исполнитель';

  @override
  String get trackDuration => 'Длительность';

  @override
  String get openTrackInFlo => 'Открыть трек в FLO';

  @override
  String get copyTitle => 'Скопировать название';

  @override
  String get titleCopied => 'Название скопировано';

  @override
  String get historyTitle => 'Недавние';

  @override
  String get favoritesTitle => 'Избранное';

  @override
  String get addFavorite => 'Добавить в избранное';

  @override
  String get removeFavorite => 'Убрать из избранного';

  @override
  String get clearHistory => 'Очистить историю';

  @override
  String get removeFromHistory => 'Убрать из недавних';

  @override
  String chartUpdated(String time) {
    return 'Обновлено $time';
  }

  @override
  String get filterNewOnly => 'Только новые';

  @override
  String get moreActions => 'Ещё';

  @override
  String get noNewTracksMessage => 'Новых треков в этом списке сейчас нет.';

  @override
  String get showAllTracks => 'Показать все треки';

  @override
  String get clearFilters => 'Сбросить поиск и фильтр';

  @override
  String get historyCleared => 'История очищена';

  @override
  String get undo => 'Отменить';

  @override
  String get exportCsvCopied => 'CSV скопирован в буфер обмена';
}
