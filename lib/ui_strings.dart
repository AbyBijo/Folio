/// Minimal English/Malayalam UI strings. Document language is independent.
class FolioStrings {
  final String lang; // en | ml
  const FolioStrings(this.lang);
  bool get ml => lang == 'ml';
  String t(String en, String mlText) => ml ? mlText : en;

  String get library => t('Library', 'ലൈബ്രറി');
  String get search => t('Search documents', 'രേഖകൾ തിരയുക');
  String get newDoc => t('New', 'പുതിയത്');
  String get import => t('Import', 'ഇറക്കുമതി');
  String get settings => t('Settings', 'ക്രമീകരണങ്ങൾ');
  String get all => t('All', 'എല്ലാം');
  String get favourites => t('Favourites', 'പ്രിയപ്പെട്ടവ');
  String get trash => t('Trash', 'ചവറ്റുകുട്ട');
  String get write => t('Write', 'എഴുതുക');
  String get preview => t('Preview', 'മുൻകാഴ്ച');
  String get export => t('Export', 'കയറ്റുമതി');
  String get text => t('Text', 'വാചകം');
  String get design => t('Design', 'രൂപകൽപ്പന');
  String get page => t('Page', 'പേജ്');
  String get cover => t('Cover', 'കവർ');
  String get details => t('Details', 'വിശദാംശങ്ങൾ');
  String get appearance => t('Appearance', 'രൂപഭാവം');
  String get language => t('App language', 'ആപ്പ് ഭാഷ');
  String get saved => t('Saved', 'സംരക്ഷിച്ചു');
  String get saving => t('Saving…', 'സംരക്ഷിക്കുന്നു…');
  String get unsaved => t('Unsaved', 'സംരക്ഷിച്ചിട്ടില്ല');
  String get duplicate => t('Duplicate', 'പകർപ്പ്');
  String get delete => t('Delete', 'ഇല്ലാതാക്കുക');
  String get restore => t('Restore', 'പുനഃസ്ഥാപിക്കുക');
  String get cancel => t('Cancel', 'റദ്ദാക്കുക');
  String get print => t('Print', 'അച്ചടിക്കുക');
}
