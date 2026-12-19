/// Complete English/Malayalam UI strings for Folio.
///
/// Every user-visible label, hint, dialog, menu and message in the app
/// is routed through this table. Document content is never translated.
/// Malayalam entries are standard written Malayalam; unavoidable
/// technical names (PDF, Markdown, TTF/OTF, HEX) stay as-is.
///
/// The two maps must keep identical keys — a unit test enforces parity
/// so a new English string can never ship without its Malayalam twin.
class FolioStrings {
  final String lang; // en | ml
  const FolioStrings(this.lang);
  bool get ml => lang == 'ml';

  String _s(String key) => (ml ? _ml[key] : _en[key]) ?? _en[key] ?? key;

  String _f(String key, Map<String, Object> values) {
    var out = _s(key);
    values.forEach((k, v) => out = out.replaceAll('{$k}', '$v'));
    return out;
  }

  static const Map<String, String> english = _en;
  static const Map<String, String> malayalam = _ml;

  String get library => _s('library');
  String get search => _s('search');
  String get newDoc => _s('newDoc');
  String get import => _s('import');
  String get settings => _s('settings');
  String get all => _s('all');
  String get favourites => _s('favourites');
  String get trash => _s('trash');
  String get openPdf => _s('openPdf');
  String get untitled => _s('untitled');
  String get noAuthor => _s('noAuthor');
  String get imported => _s('imported');
  String get sharedText => _s('sharedText');
  String get importedFont => _s('importedFont');
  String get copySuffix => _s('copySuffix');
  String get emptyLibrary => _s('emptyLibrary');
  String get emptyTrash => _s('emptyTrash');
  String emptyTrashCount(int n) => _f('emptyTrashCount', {'n': n});
  String get emptyTrashTitle => _s('emptyTrashTitle');
  String emptyTrashBody(int n) => _f('emptyTrashBody', {'n': n});
  String get trashEmptied => _s('trashEmptied');
  String get movedToTrash => _s('movedToTrash');
  String get moveToTrash => _s('moveToTrash');
  String get deleteForever => _s('deleteForever');
  String deleteForeverTitle(String title) =>
      _f('deleteForeverTitle', {'title': title});
  String get cannotUndo => _s('cannotUndo');
  String get favourite => _s('favourite');
  String get removeFavourite => _s('removeFavourite');
  String get moveToFolder => _s('moveToFolder');
  String get folder => _s('folder');
  String get folderHint => _s('folderHint');
  String get save => _s('save');
  String get cancel => _s('cancel');
  String get delete => _s('delete');
  String get duplicate => _s('duplicate');
  String get restore => _s('restore');
  String wordsCount(int n) => _f('wordsCount', {'n': n});
  String importFailed(Object e) => _f('importFailed', {'e': e});
  String couldNotOpenPdf(Object e) => _f('couldNotOpenPdf', {'e': e});
  String get write => _s('write');
  String get preview => _s('preview');
  String get export => _s('export');
  String get text => _s('text');
  String get design => _s('design');
  String get page => _s('page');
  String get cover => _s('cover');
  String get details => _s('details');
  String get saved => _s('saved');
  String get saving => _s('saving');
  String get unsaved => _s('unsaved');
  String get undo => _s('undo');
  String get redo => _s('redo');
  String get writeHint => _s('writeHint');
  String get writeHintSyntax => _s('writeHintSyntax');
  String get exportPrintablePdf => _s('exportPrintablePdf');
  String get exportSearchablePdf => _s('exportSearchablePdf');
  String get print => _s('print');
  String get exportTemplate => _s('exportTemplate');
  String get exportTxt => _s('exportTxt');
  String get backUpProject => _s('backUpProject');
  String get preparingPdf => _s('preparingPdf');
  String renderingPage(int x, int y) => _f('renderingPage', {'x': x, 'y': y});
  String saveFileNamed(String name) => _f('saveFileNamed', {'name': name});
  String shareFileNamed(String name) => _f('shareFileNamed', {'name': name});
  String savedFileNamed(String name) => _f('savedFileNamed', {'name': name});
  String get saveCancelled => _s('saveCancelled');
  String get shareFailed => _s('shareFailed');
  String exportFailed(Object e) => _f('exportFailed', {'e': e});
  String get printFailed => _s('printFailed');
  String get printSearchableNote => _s('printSearchableNote');
  String get exactRenderFallback => _s('exactRenderFallback');
  String get templateSaved => _s('templateSaved');
  String get uploadFromFile => _s('uploadFromFile');
  String get uploadFromFileHint => _s('uploadFromFileHint');
  String get append => _s('append');
  String get replace => _s('replace');
  String get appendToText => _s('appendToText');
  String get replaceText => _s('replaceText');
  String uploadChoiceBody(String name, int chars) =>
      _f('uploadChoiceBody', {'name': name, 'chars': chars});
  String get textAdded => _s('textAdded');
  String get textReplaced => _s('textReplaced');
  String get readingFile => _s('readingFile');
  String get pdfNoTextTitle => _s('pdfNoTextTitle');
  String get pdfNoTextBody => _s('pdfNoTextBody');
  String get openInEditPdf => _s('openInEditPdf');
  String get docUnsupported => _s('docUnsupported');
  String get fileTypeUnsupported => _s('fileTypeUnsupported');
  String get fileEmpty => _s('fileEmpty');
  String get insertHeading => _s('insertHeading');
  String get insertQuote => _s('insertQuote');
  String get insertList => _s('insertList');
  String get insertBreak => _s('insertBreak');
  String get bold => _s('bold');
  String get italic => _s('italic');
  String get markdownShortcuts => _s('markdownShortcuts');
  String get textHelp => _s('textHelp');
  String wordsChars(int words, int chars) =>
      _f('wordsChars', {'words': words, 'chars': chars});
  String wordsCharsPages(int words, int chars, int pages) =>
      _f('wordsCharsPages', {'words': words, 'chars': chars, 'pages': pages});
  String get themes => _s('themes');
  String themeName(int i) => _s('theme$i');
  String get bodyFont => _s('bodyFont');
  String get titleHeadings => _s('titleHeadings');
  String get matchBody => _s('matchBody');
  String get custom => _s('custom');
  String get addCustomFont => _s('addCustomFont');
  String get chooseFontFile => _s('chooseFontFile');
  String fontImportFailed(Object e) => _f('fontImportFailed', {'e': e});
  String get templates => _s('templates');
  String presetName(int i) => _s('preset$i');
  String get template => _s('template');
  String get saveDesignTemplate => _s('saveDesignTemplate');
  String get saveCurrentDesignTemplate => _s('saveCurrentDesignTemplate');
  String get templateName => _s('templateName');
  String get malayalamFallback => _s('malayalamFallback');
  String get serif => _s('serif');
  String get sans => _s('sans');
  String get textSize => _s('textSize');
  String get lineSpacing => _s('lineSpacing');
  String get paragraphSpacing => _s('paragraphSpacing');
  String get headingScale => _s('headingScale');
  String get alignment => _s('alignment');
  String get left => _s('left');
  String get center => _s('center');
  String get right => _s('right');
  String get colors => _s('colors');
  String get paper => _s('paper');
  String get ink => _s('ink');
  String get accent => _s('accent');
  String get customHex => _s('customHex');
  String get enterColour => _s('enterColour');
  String contrastGood(String ratio) => _f('contrastGood', {'ratio': ratio});
  String contrastLow(String ratio) => _f('contrastLow', {'ratio': ratio});
  String get paperSize => _s('paperSize');
  String pageFormatName(String format) => _s('format$format');
  String get orientation => _s('orientation');
  String get portrait => _s('portrait');
  String get landscape => _s('landscape');
  String get pageMargins => _s('pageMargins');
  String get includeCover => _s('includeCover');
  String get enableCoverPhoto => _s('enableCoverPhoto');
  String get artwork => _s('artwork');
  String get mountains => _s('mountains');
  String get plain => _s('plain');
  String get photoFull => _s('photoFull');
  String get photoLower => _s('photoLower');
  String get customCoverImage => _s('customCoverImage');
  String get uploadCoverImage => _s('uploadCoverImage');
  String get replaceCoverImage => _s('replaceCoverImage');
  String get remove => _s('remove');
  String get imageTooLarge => _s('imageTooLarge');
  String get dragCoverHint => _s('dragCoverHint');
  String get photoScale => _s('photoScale');
  String get photoX => _s('photoX');
  String get photoY => _s('photoY');
  String get cropLeft => _s('cropLeft');
  String get cropRight => _s('cropRight');
  String get cropTop => _s('cropTop');
  String get cropBottom => _s('cropBottom');
  String get darkOverlay => _s('darkOverlay');
  String get resetPhotoEditing => _s('resetPhotoEditing');
  String get title => _s('title');
  String get subtitle => _s('subtitle');
  String get author => _s('author');
  String get titleSize => _s('titleSize');
  String get position => _s('position');
  String get headerFooter => _s('headerFooter');
  String get runningHeader => _s('runningHeader');
  String get footer => _s('footer');
  String get templateTokensHint => _s('templateTokensHint');
  String get pageNumbers => _s('pageNumbers');
  String get dividerLines => _s('dividerLines');
  String get firstPageNumber => _s('firstPageNumber');
  String get headerFooterSize => _s('headerFooterSize');
  String get backUpCurrentProject => _s('backUpCurrentProject');
  String get restoreFolioProject => _s('restoreFolioProject');
  String restoredToLibrary(String title) =>
      _f('restoredToLibrary', {'title': title});
  String restoreFailed(Object e) => _f('restoreFailed', {'e': e});
  String get appearance => _s('appearance');
  String get system => _s('system');
  String get light => _s('light');
  String get dark => _s('dark');
  String get language => _s('language');
  String get customFonts => _s('customFonts');
  String get noCustomFonts => _s('noCustomFonts');
  String get importFontHint => _s('importFontHint');
  String get font => _s('font');
  String get availableInDesign => _s('availableInDesign');
  String get addCustomFontShort => _s('addCustomFontShort');
  String get fontAdded => _s('fontAdded');
  String get noSavedTemplates => _s('noSavedTemplates');
  String get saveTemplateHint => _s('saveTemplateHint');
  String get about => _s('about');
  String aboutVersion(int docs) => _f('aboutVersion', {'docs': docs});
  String get openSourceLicenses => _s('openSourceLicenses');
  String get viewOnboarding => _s('viewOnboarding');
  String get aboutDeveloper => _s('aboutDeveloper');
  String get developerOfFolio => _s('developerOfFolio');
  String get website => _s('website');
  String get linkCopied => _s('linkCopied');
  String get buyMeCoffee => _s('buyMeCoffee');
  String get changingLanguage => _s('changingLanguage');
  String get systemMode => _s('systemMode');
  String get lightMode => _s('lightMode');
  String get darkMode => _s('darkMode');
  String get exportQuality => _s('exportQuality');
  String get exportQualityHint => _s('exportQualityHint');
  String qualityName(int dpi) => _s('quality$dpi');
  String get linkOpenFailed => _s('linkOpenFailed');
  String get skip => _s('skip');
  String get next => _s('next');
  String get getStarted => _s('getStarted');
  String onboardingTitle(int i) => _s('onboardingTitle$i');
  String onboardingBody(int i) => _s('onboardingBody$i');
  String get pdfNoPages => _s('pdfNoPages');
  String get pdfAtLeastOnePage => _s('pdfAtLeastOnePage');
  String deletePageTitle(int n) => _f('deletePageTitle', {'n': n});
  String get deletePageBody => _s('deletePageBody');
  String get pageComposeFailed => _s('pageComposeFailed');
  String get exportEditedCopy => _s('exportEditedCopy');
  String get saveEditedPdf => _s('saveEditedPdf');
  String get shareEditedPdf => _s('shareEditedPdf');
  String couldNotOpenPdfBody(Object e) => _f('couldNotOpenPdfBody', {'e': e});
  String get previousPage => _s('previousPage');
  String get nextPage => _s('nextPage');
  String get rotatePage => _s('rotatePage');
  String get movePageEarlier => _s('movePageEarlier');
  String get movePageLater => _s('movePageLater');
  String get deletePage => _s('deletePage');
  String get view => _s('view');
  String get draw => _s('draw');
  String get highlight => _s('highlight');
  String get clear => _s('clear');


  // 1.4.0 writing studio
  String get insert => _s('insert');
  String get format => _s('format');
  String get tools => _s('tools');
  String get heading1 => _s('heading1');
  String get heading2 => _s('heading2');
  String get heading3 => _s('heading3');
  String get underline => _s('underline');
  String get strikethrough => _s('strikethrough');
  String get quote => _s('quote');
  String get bulletList => _s('bulletList');
  String get numberedList => _s('numberedList');
  String get textColour => _s('textColour');
  String get sizeSmall => _s('sizeSmall');
  String get sizeNormal => _s('sizeNormal');
  String get sizeLarge => _s('sizeLarge');
  String get sizeExtraLarge => _s('sizeExtraLarge');
  String get pageBreak => _s('pageBreak');
  String get sectionBreak => _s('sectionBreak');
  String get chapterBreak => _s('chapterBreak');
  String get findReplace => _s('findReplace');
  String get find => _s('find');
  String get replaceWith => _s('replaceWith');
  String get addText => _s('addText');
  String get matchCase => _s('matchCase');
  String get wholeWord => _s('wholeWord');
  String get previous => _s('previous');
  String get addBefore => _s('addBefore');
  String get addAfter => _s('addAfter');
  String get one => _s('one');
  String get allExcept => _s('allExcept');
  String matchesCount(int n) => _f('matchesCount', {'n': n});
  String matchOf(int x, int y) => _f('matchOf', {'x': x, 'y': y});
  String get noMatches => _s('noMatches');
  String get skipThis => _s('skipThis');
  String doneSkipped(int n, int skipped) =>
      _f('doneSkipped', {'n': n, 'skipped': skipped});
  String get chapters => _s('chapters');
  String get outline => _s('outline');
  String get chunks => _s('chunks');
  String get chapter => _s('chapter');
  String get untitledChapter => _s('untitledChapter');
  String get renameChapter => _s('renameChapter');
  String get chapterTitle => _s('chapterTitle');
  String get moveUp => _s('moveUp');
  String get moveDown => _s('moveDown');
  String get chapterNewPage => _s('chapterNewPage');
  String get chaptersEmpty => _s('chaptersEmpty');
  String get outlineEmpty => _s('outlineEmpty');
  String get duplicateBlock => _s('duplicateBlock');
  String get deleteBlock => _s('deleteBlock');
  String get splitHere => _s('splitHere');
  String get mergeNext => _s('mergeNext');
  String get goToPage => _s('goToPage');
  String get go => _s('go');
  String get focusMode => _s('focusMode');
  String get typewriter => _s('typewriter');
  String get exitFocus => _s('exitFocus');
  String get saveNow => _s('saveNow');
  // 1.4.0 first launch
  String get white => _s('white');
  String get caughtUpTitle => _s('caughtUpTitle');
  String get caughtUpBody => _s('caughtUpBody');
  String get continueText => _s('continueText');
  String get chooseTheme => _s('chooseTheme');
  String get chooseThemeBody => _s('chooseThemeBody');
  String get appearanceUpdated => _s('appearanceUpdated');
  String tourTitle(int i) => _s('tourTitle$i');
  String tourBody(int i) => _s('tourBody$i');
  // 1.4.0 settings
  String get writing => _s('writing');
  String get accessibility => _s('accessibility');
  String get utility => _s('utility');
  String get accentColour => _s('accentColour');
  String get appTextSize => _s('appTextSize');
  String get reduceBlur => _s('reduceBlur');
  String get defaultTemplate => _s('defaultTemplate');
  String get none => _s('none');
  String get autosave => _s('autosave');
  String get autosaveInterval => _s('autosaveInterval');
  String get focusDefault => _s('focusDefault');
  String get typewriterDefault => _s('typewriterDefault');
  String get markdownDefault => _s('markdownDefault');
  String get defaultExport => _s('defaultExport');
  String get printablePdf => _s('printablePdf');
  String get searchablePdf => _s('searchablePdf');
  String get defaultPageSize => _s('defaultPageSize');
  String get defaultMargin => _s('defaultMargin');
  String get filenamePattern => _s('filenamePattern');
  String get filenameTitle => _s('filenameTitle');
  String get filenameTitleFolio => _s('filenameTitleFolio');
  String get filenameDateTitle => _s('filenameDateTitle');
  String get largerText => _s('largerText');
  String get highContrast => _s('highContrast');
  String get reduceMotion => _s('reduceMotion');
  String get reduceTransparency => _s('reduceTransparency');
  String get largeTouchTargets => _s('largeTouchTargets');
  String get haptics => _s('haptics');
  String get storage => _s('storage');
  String storageUsed(String size) => _f('storageUsed', {'size': size});
  String get clearCache => _s('clearCache');
  String cacheCleared(String size) => _f('cacheCleared', {'size': size});
  String get backupAll => _s('backupAll');
  String get restoreAll => _s('restoreAll');
  String restoreAllBody(int n) => _f('restoreAllBody', {'n': n});
  String restoredAll(int n) => _f('restoredAll', {'n': n});
  String get notLibraryBackup => _s('notLibraryBackup');
  String get replayTour => _s('replayTour');
  // 1.4.0 about
  String get features => _s('features');
  String get aboutAppBody => _s('aboutAppBody');
  String featureLine(int i) => _s('feature$i');
  String versionLabel(String v) => _f('versionLabel', {'v': v});

  static const Map<String, String> _en = {
    'library': 'Library',
    'search': 'Search documents',
    'newDoc': 'New',
    'import': 'Import',
    'settings': 'Settings',
    'all': 'All',
    'favourites': 'Favourites',
    'trash': 'Trash',
    'openPdf': 'Open PDF',
    'untitled': 'Untitled',
    'noAuthor': 'No author',
    'imported': 'Imported',
    'sharedText': 'Shared text',
    'importedFont': 'Imported font',
    'copySuffix': 'copy',
    'emptyLibrary': 'No documents yet.\nTap New, Import, or Open PDF to begin.',
    'emptyTrash': 'Empty trash',
    'emptyTrashCount': 'Empty trash ({n})',
    'emptyTrashTitle': 'Empty trash?',
    'emptyTrashBody':
        '{n} document(s) will be deleted forever. This cannot be undone.',
    'trashEmptied': 'Trash emptied',
    'movedToTrash': 'Moved to Trash',
    'moveToTrash': 'Move to Trash',
    'deleteForever': 'Delete forever',
    'deleteForeverTitle': 'Delete “{title}” forever?',
    'cannotUndo': 'This cannot be undone.',
    'favourite': 'Favourite',
    'removeFavourite': 'Remove favourite',
    'moveToFolder': 'Move to folder',
    'folder': 'Folder',
    'folderHint': 'Folder name (empty = no folder)',
    'save': 'Save',
    'cancel': 'Cancel',
    'delete': 'Delete',
    'duplicate': 'Duplicate',
    'restore': 'Restore',
    'wordsCount': '{n} words',
    'importFailed': 'Import failed: {e}',
    'couldNotOpenPdf': 'Could not open PDF: {e}',
    'write': 'Write',
    'preview': 'Preview',
    'export': 'Export',
    'text': 'Text',
    'design': 'Design',
    'page': 'Page',
    'cover': 'Cover',
    'details': 'Details',
    'saved': 'Saved',
    'saving': 'Saving…',
    'unsaved': 'Unsaved',
    'undo': 'Undo',
    'redo': 'Redo',
    'writeHint': 'Write here…',
    'writeHintSyntax': 'Write here…  # Heading   > Quote   --- Page break',
    'exportPrintablePdf': 'Export as printable PDF',
    'exportSearchablePdf': 'Export as searchable PDF',
    'print': 'Print',
    'exportTemplate': 'Export as template',
    'exportTxt': 'Export TXT',
    'backUpProject': 'Back up project',
    'preparingPdf': 'Preparing PDF…',
    'renderingPage': 'Rendering page {x} of {y}',
    'saveFileNamed': 'Save {name}',
    'shareFileNamed': 'Share {name}',
    'savedFileNamed': 'Saved {name}',
    'saveCancelled': 'Save cancelled — nothing was written',
    'shareFailed': 'Share could not start',
    'exportFailed': 'Export failed: {e}',
    'printFailed': 'Print could not start on this device',
    'printSearchableNote':
        'Printed with searchable layout; Malayalam may not shape',
    'exactRenderFallback':
        'Printable render failed; using searchable PDF instead',
    'templateSaved': 'Template saved',
    'uploadFromFile': 'Upload from file',
    'uploadFromFileHint':
        'Text, Markdown, JSON, PDF or DOCX — added to this document.',
    'append': 'Append',
    'replace': 'Replace',
    'appendToText': 'Append to text',
    'replaceText': 'Replace text',
    'uploadChoiceBody':
        '“{name}” has {chars} characters. Add it to the end of this document, or replace the current text?',
    'textAdded': 'Text added from file',
    'textReplaced': 'Text replaced from file',
    'readingFile': 'Reading file…',
    'pdfNoTextTitle': 'No readable text in this PDF',
    'pdfNoTextBody':
        'This PDF may be scanned images, or its text is encoded in a way Folio cannot read yet. You can open it in Edit PDF instead.',
    'openInEditPdf': 'Open in Edit PDF',
    'docUnsupported':
        'Old .doc files are not supported. Save it as .docx or PDF and try again.',
    'fileTypeUnsupported':
        'This file type cannot be added as text. Try TXT, Markdown, JSON, PDF or DOCX.',
    'fileEmpty': 'That file has no text to add',
    'insertHeading': '# Heading',
    'insertQuote': '> Quote',
    'insertList': '- List',
    'insertBreak': '--- Break',
    'bold': 'Bold',
    'italic': 'Italic',
    'markdownShortcuts': 'Format Markdown shortcuts',
    'textHelp':
        'Edit the text in Write mode. # headings, > quotes, - lists, --- page breaks, **bold**, *italic* and [links](https://…) are recognised when Markdown shortcuts are on.',
    'wordsChars': '{words} words · {chars} characters',
    'wordsCharsPages': '{words} words · {chars} characters · {pages} pages',
    'themes': 'Themes',
    'theme0': 'Editorial',
    'theme1': 'Midnight',
    'theme2': 'Botanical',
    'theme3': 'Modern',
    'bodyFont': 'Body font',
    'titleHeadings': 'Title & headings',
    'matchBody': 'Match body',
    'custom': 'Custom',
    'addCustomFont': 'Add custom font (TTF/OTF)',
    'chooseFontFile': 'Choose a TTF or OTF font file',
    'fontImportFailed': 'Font import failed: {e}',
    'templates': 'Templates',
    'preset0': 'Poetry',
    'preset1': 'Essay',
    'preset2': 'Night notes',
    'preset3': 'Garden journal',
    'template': 'Template',
    'saveDesignTemplate': 'Save design as template',
    'saveCurrentDesignTemplate': 'Save current design as template',
    'templateName': 'Template name',
    'malayalamFallback': 'Malayalam fallback',
    'serif': 'Serif',
    'sans': 'Sans',
    'textSize': 'Text size',
    'lineSpacing': 'Line spacing',
    'paragraphSpacing': 'Paragraph spacing',
    'headingScale': 'Heading scale',
    'alignment': 'Alignment',
    'left': 'Left',
    'center': 'Center',
    'right': 'Right',
    'colors': 'Colors',
    'paper': 'Paper',
    'ink': 'Ink',
    'accent': 'Accent',
    'customHex': 'Custom HEX',
    'enterColour': 'Enter a colour like #ED5325',
    'contrastGood': 'Text contrast {ratio}:1 — Good',
    'contrastLow': 'Text contrast {ratio}:1 — Try 4.5:1 or higher',
    'paperSize': 'Paper size',
    'formatA4': 'A4',
    'formatA5': 'A5',
    'formatLetter': 'Letter',
    'formatLegal': 'Legal',
    'formatBook': 'Book',
    'formatPhone': 'Phone',
    'orientation': 'Orientation',
    'portrait': 'Portrait',
    'landscape': 'Landscape',
    'pageMargins': 'Page margins',
    'includeCover': 'Include cover',
    'enableCoverPhoto': 'Enable cover to add a photo',
    'artwork': 'Artwork',
    'mountains': 'Mountains',
    'plain': 'Plain',
    'photoFull': 'Photo — full background',
    'photoLower': 'Photo — lower half',
    'customCoverImage': 'Custom cover image',
    'uploadCoverImage': 'Upload cover image',
    'replaceCoverImage': 'Replace cover image',
    'remove': 'Remove',
    'imageTooLarge': 'Image is very large (over 12 MB)',
    'dragCoverHint':
        'Drag the cover in Preview to reposition, or use the sliders.',
    'photoScale': 'Photo scale',
    'photoX': 'Photo X position',
    'photoY': 'Photo Y position',
    'cropLeft': 'Crop left',
    'cropRight': 'Crop right',
    'cropTop': 'Crop top',
    'cropBottom': 'Crop bottom',
    'darkOverlay': 'Dark overlay',
    'resetPhotoEditing': 'Reset photo editing',
    'title': 'Title',
    'subtitle': 'Subtitle',
    'author': 'Author',
    'titleSize': 'Title size',
    'position': 'Position',
    'headerFooter': 'Header & footer',
    'runningHeader': 'Running header',
    'footer': 'Footer',
    'templateTokensHint': 'Use {title}, {author}, {page} and {pages}.',
    'pageNumbers': 'Page numbers',
    'dividerLines': 'Divider lines',
    'firstPageNumber': 'First page number',
    'headerFooterSize': 'Header/footer size',
    'backUpCurrentProject': 'Back up current project (.folio.json)',
    'restoreFolioProject': 'Restore Folio project',
    'restoredToLibrary': 'Restored “{title}” to Library',
    'restoreFailed': 'Restore failed: {e}',
    'appearance': 'Appearance',
    'system': 'System',
    'light': 'Light',
    'dark': 'Dark',
    'language': 'App language',
    'customFonts': 'Custom fonts',
    'noCustomFonts': 'No custom fonts yet',
    'importFontHint': 'Import a TTF/OTF to use in Design',
    'font': 'Font',
    'availableInDesign': 'Available in Design',
    'addCustomFontShort': 'Add custom font',
    'fontAdded': 'Font added — choose it in Design',
    'noSavedTemplates': 'No saved templates',
    'saveTemplateHint': 'Save one from Design in any document',
    'about': 'About',
    'aboutVersion':
        'Version 1.4.0 · {docs} documents · Offline\nFonts: Lora, DM Sans, Noto Malayalam (SIL OFL 1.1)',
    'openSourceLicenses': 'Open-source licenses',
    'viewOnboarding': 'View introduction again',
    'aboutDeveloper': 'About Developer',
    'developerOfFolio': 'Developer of Folio',
    'website': 'Website',
    'linkCopied': 'Link copied',
    'buyMeCoffee': 'Buy Me a Coffee',
    'changingLanguage': 'Changing language',
    'systemMode': 'System mode',
    'lightMode': 'Light mode',
    'darkMode': 'Dark mode',
    'exportQuality': 'Export quality',
    'exportQualityHint':
        'Printable PDF and print resolution. Higher DPI means sharper pages, larger files and slower export.',
    'quality150': 'Standard',
    'quality200': 'High',
    'quality300': 'Print',
    'quality400': 'Maximum',
    'linkOpenFailed': 'Could not open the link',
    'skip': 'Skip',
    'next': 'Next',
    'getStarted': 'Get started',
    'onboardingTitle0': 'Write beautifully',
    'onboardingBody0':
        'Create documents in English and Malayalam. Everything is saved automatically, on your phone only.',
    'onboardingTitle1': 'Design your cover',
    'onboardingBody1':
        'Themes, fonts, page size and a cover photo you can place, scale and crop — exactly as it will print.',
    'onboardingTitle2': 'Edit and export PDFs',
    'onboardingBody2':
        'Open any PDF to reorder pages and annotate. Export a printable PDF, a searchable PDF, or print directly.',
    'pdfNoPages': 'This PDF has no pages',
    'pdfAtLeastOnePage': 'A PDF needs at least one page',
    'deletePageTitle': 'Delete page {n}?',
    'deletePageBody':
        'Only this working copy changes. Your original file is untouched.',
    'pageComposeFailed': 'Page could not be composed',
    'exportEditedCopy': 'Export edited copy',
    'saveEditedPdf': 'Save edited PDF (page images)',
    'shareEditedPdf': 'Share edited PDF (page images)',
    'couldNotOpenPdfBody': 'Could not open this PDF.\n{e}',
    'previousPage': 'Previous page',
    'nextPage': 'Next page',
    'rotatePage': 'Rotate page',
    'movePageEarlier': 'Move page earlier',
    'movePageLater': 'Move page later',
    'deletePage': 'Delete page',
    'view': 'View',
    'draw': 'Draw',
    'highlight': 'Highlight',
    'clear': 'Clear',
    'insert': 'Insert',
    'format': 'Format',
    'tools': 'Tools',
    'heading1': 'Heading 1',
    'heading2': 'Heading 2',
    'heading3': 'Heading 3',
    'underline': 'Underline',
    'strikethrough': 'Strikethrough',
    'quote': 'Quote',
    'bulletList': 'Bullet list',
    'numberedList': 'Numbered list',
    'textColour': 'Text colour',
    'sizeSmall': 'Small',
    'sizeNormal': 'Normal',
    'sizeLarge': 'Large',
    'sizeExtraLarge': 'Extra large',
    'pageBreak': 'Page break',
    'sectionBreak': 'Section break',
    'chapterBreak': 'Chapter break',
    'findReplace': 'Find & replace',
    'find': 'Find',
    'replaceWith': 'Replace with',
    'addText': 'Text to add',
    'matchCase': 'Match case',
    'wholeWord': 'Whole word',
    'previous': 'Previous',
    'addBefore': 'Add before',
    'addAfter': 'Add after',
    'one': 'One',
    'allExcept': 'All except',
    'matchesCount': '{n} matches',
    'matchOf': '{x} of {y}',
    'noMatches': 'No matches',
    'skipThis': 'Skip this one',
    'doneSkipped': 'Done: {n} · Skipped: {skipped}',
    'chapters': 'Chapters',
    'outline': 'Outline',
    'chunks': 'Block',
    'chapter': 'Chapter',
    'untitledChapter': 'Untitled chapter',
    'renameChapter': 'Rename chapter',
    'chapterTitle': 'Chapter title',
    'moveUp': 'Move up',
    'moveDown': 'Move down',
    'chapterNewPage': 'Start on new page',
    'chaptersEmpty': 'Add a Heading 1 to start a chapter',
    'outlineEmpty': 'Headings will appear here',
    'duplicateBlock': 'Duplicate block',
    'deleteBlock': 'Delete block',
    'splitHere': 'Split here',
    'mergeNext': 'Merge with next',
    'goToPage': 'Go to page',
    'go': 'Go',
    'focusMode': 'Focus mode',
    'typewriter': 'Typewriter scrolling',
    'exitFocus': 'Exit focus',
    'saveNow': 'Save now',
    'white': 'White',
    'caughtUpTitle': "You're all caught up",
    'caughtUpBody': 'Everything is ready. Your words, your pages, your book.',
    'continueText': 'Continue',
    'chooseTheme': 'Choose your theme',
    'chooseThemeBody': 'You can change this anytime in Settings.',
    'appearanceUpdated': 'Appearance updated',
    'tourTitle0': 'New document',
    'tourBody0': 'Start a fresh page here.',
    'tourTitle1': 'Import',
    'tourBody1': 'Bring in text, Markdown, DOCX or a backup.',
    'tourTitle2': 'Open PDF',
    'tourBody2': 'Reorder, rotate and annotate any PDF.',
    'tourTitle3': 'Settings',
    'tourBody3': 'Theme, language, export and accessibility.',
    'tourTitle4': 'Search & filters',
    'tourBody4': 'Find documents, favourites, folders and trash.',
    'writing': 'Writing',
    'accessibility': 'Accessibility',
    'utility': 'Utility',
    'accentColour': 'Accent colour',
    'appTextSize': 'App text size',
    'reduceBlur': 'Reduce blur',
    'defaultTemplate': 'Default template',
    'none': 'None',
    'autosave': 'Autosave',
    'autosaveInterval': 'Autosave delay',
    'focusDefault': 'Focus mode by default',
    'typewriterDefault': 'Typewriter scrolling by default',
    'markdownDefault': 'Markdown shortcuts by default',
    'defaultExport': 'Default export',
    'printablePdf': 'Printable PDF',
    'searchablePdf': 'Searchable PDF',
    'defaultPageSize': 'Default page size',
    'defaultMargin': 'Default margin',
    'filenamePattern': 'Export filename',
    'filenameTitle': 'Title',
    'filenameTitleFolio': 'Title - Folio',
    'filenameDateTitle': 'Date + Title',
    'largerText': 'Larger text',
    'highContrast': 'High contrast',
    'reduceMotion': 'Reduce motion',
    'reduceTransparency': 'Reduce transparency',
    'largeTouchTargets': 'Larger touch targets',
    'haptics': 'Haptics',
    'storage': 'Storage',
    'storageUsed': '{size} used on this phone',
    'clearCache': 'Clear cache',
    'cacheCleared': 'Cache cleared · {size} freed',
    'backupAll': 'Back up everything',
    'restoreAll': 'Restore everything',
    'restoreAllBody':
        '{n} document(s) will be added as copies. Nothing you have now is overwritten.',
    'restoredAll': 'Restored {n} document(s)',
    'notLibraryBackup': 'That is not a Folio library backup',
    'replayTour': 'Replay tour',
    'features': 'Features',
    'aboutAppBody':
        'Folio is a quiet PDF studio for writers — English and Malayalam, fully offline, no account. Your documents never leave your phone unless you share them.',
    'feature0': 'Write with find & replace, chapters and outline',
    'feature1': 'Design covers, themes, fonts and page layout',
    'feature2': 'Malayalam that shapes exactly as previewed',
    'feature3': 'Printable and searchable PDF, print, TXT, backup',
    'feature4': 'Edit PDFs: pages, rotation, annotations',
    'versionLabel': 'Version {v}',
  };

  static const Map<String, String> _ml = {
    'library': 'ലൈബ്രറി',
    'search': 'രേഖകൾ തിരയുക',
    'newDoc': 'പുതിയത്',
    'import': 'ഇറക്കുമതി ചെയ്യുക',
    'settings': 'ക്രമീകരണങ്ങൾ',
    'all': 'എല്ലാം',
    'favourites': 'പ്രിയപ്പെട്ടവ',
    'trash': 'ചവറ്റുകുട്ട',
    'openPdf': 'PDF തുറക്കുക',
    'untitled': 'തലക്കെട്ടില്ലാത്തത്',
    'noAuthor': 'രചയിതാവില്ല',
    'imported': 'ഇറക്കുമതി ചെയ്തത്',
    'sharedText': 'പങ്കിട്ട വാചകം',
    'importedFont': 'ഇറക്കുമതി ചെയ്ത ഫോണ്ട്',
    'copySuffix': 'പകർപ്പ്',
    'emptyLibrary':
        'ഇതുവരെ രേഖകളൊന്നുമില്ല.\nതുടങ്ങാൻ പുതിയത്, ഇറക്കുമതി അല്ലെങ്കിൽ PDF തുറക്കുക അമർത്തുക.',
    'emptyTrash': 'ചവറ്റുകുട്ട ഒഴിവാക്കുക',
    'emptyTrashCount': 'ചവറ്റുകുട്ട ഒഴിവാക്കുക ({n})',
    'emptyTrashTitle': 'ചവറ്റുകുട്ട ഒഴിവാക്കണോ?',
    'emptyTrashBody':
        '{n} രേഖ(കൾ) എന്നെന്നേക്കുമായി ഇല്ലാതാക്കും. ഇത് തിരിച്ചെടുക്കാനാവില്ല.',
    'trashEmptied': 'ചവറ്റുകുട്ട ഒഴിവാക്കി',
    'movedToTrash': 'ചവറ്റുകുട്ടയിലേക്ക് മാറ്റി',
    'moveToTrash': 'ചവറ്റുകുട്ടയിലേക്ക് മാറ്റുക',
    'deleteForever': 'എന്നെന്നേക്കുമായി ഇല്ലാതാക്കുക',
    'deleteForeverTitle': '“{title}” എന്നെന്നേക്കുമായി ഇല്ലാതാക്കണോ?',
    'cannotUndo': 'ഇത് തിരിച്ചെടുക്കാനാവില്ല.',
    'favourite': 'പ്രിയപ്പെട്ടതാക്കുക',
    'removeFavourite': 'പ്രിയപ്പെട്ടവയിൽ നിന്ന് നീക്കുക',
    'moveToFolder': 'ഫോൾഡറിലേക്ക് മാറ്റുക',
    'folder': 'ഫോൾഡർ',
    'folderHint': 'ഫോൾഡറിന്റെ പേര് (ശൂന്യമെങ്കിൽ ഫോൾഡറില്ല)',
    'save': 'സംരക്ഷിക്കുക',
    'cancel': 'റദ്ദാക്കുക',
    'delete': 'ഇല്ലാതാക്കുക',
    'duplicate': 'പകർപ്പുണ്ടാക്കുക',
    'restore': 'പുനഃസ്ഥാപിക്കുക',
    'wordsCount': '{n} വാക്കുകൾ',
    'importFailed': 'ഇറക്കുമതി പരാജയപ്പെട്ടു: {e}',
    'couldNotOpenPdf': 'PDF തുറക്കാനായില്ല: {e}',
    'write': 'എഴുതുക',
    'preview': 'മുൻകാഴ്ച',
    'export': 'കയറ്റുമതി',
    'text': 'വാചകം',
    'design': 'രൂപകൽപ്പന',
    'page': 'പേജ്',
    'cover': 'കവർ',
    'details': 'വിശദാംശങ്ങൾ',
    'saved': 'സംരക്ഷിച്ചു',
    'saving': 'സംരക്ഷിക്കുന്നു…',
    'unsaved': 'സംരക്ഷിച്ചിട്ടില്ല',
    'undo': 'പഴയപടിയാക്കുക',
    'redo': 'വീണ്ടും ചെയ്യുക',
    'writeHint': 'ഇവിടെ എഴുതുക…',
    'writeHintSyntax': 'ഇവിടെ എഴുതുക…  # തലക്കെട്ട്   > ഉദ്ധരണി   --- പേജ് വിഭജനം',
    'exportPrintablePdf': 'അച്ചടിക്കാവുന്ന PDF ആയി കയറ്റുമതി ചെയ്യുക',
    'exportSearchablePdf': 'തിരയാവുന്ന PDF ആയി കയറ്റുമതി ചെയ്യുക',
    'print': 'അച്ചടിക്കുക',
    'exportTemplate': 'മാതൃകയായി കയറ്റുമതി ചെയ്യുക',
    'exportTxt': 'TXT കയറ്റുമതി ചെയ്യുക',
    'backUpProject': 'പദ്ധതി ബാക്കപ്പ് ചെയ്യുക',
    'preparingPdf': 'PDF തയ്യാറാക്കുന്നു…',
    'renderingPage': '{y} പേജുകളിൽ {x}-ാം പേജ് തയ്യാറാക്കുന്നു',
    'saveFileNamed': '{name} സംരക്ഷിക്കുക',
    'shareFileNamed': '{name} പങ്കിടുക',
    'savedFileNamed': '{name} സംരക്ഷിച്ചു',
    'saveCancelled': 'സംരക്ഷിക്കൽ റദ്ദാക്കി — ഒന്നും എഴുതിയിട്ടില്ല',
    'shareFailed': 'പങ്കിടൽ തുടങ്ങാനായില്ല',
    'exportFailed': 'കയറ്റുമതി പരാജയപ്പെട്ടു: {e}',
    'printFailed': 'ഈ ഉപകരണത്തിൽ അച്ചടി തുടങ്ങാനായില്ല',
    'printSearchableNote':
        'തിരയാവുന്ന രൂപത്തിൽ അച്ചടിച്ചു; മലയാളം ശരിയായി രൂപപ്പെടണമെന്നില്ല',
    'exactRenderFallback':
        'അച്ചടിക്കാവുന്ന രൂപം പരാജയപ്പെട്ടു; പകരം തിരയാവുന്ന PDF ഉപയോഗിക്കുന്നു',
    'templateSaved': 'മാതൃക സംരക്ഷിച്ചു',
    'uploadFromFile': 'ഫയലിൽ നിന്ന് ചേർക്കുക',
    'uploadFromFileHint':
        'വാചകം, Markdown, JSON, PDF അല്ലെങ്കിൽ DOCX — ഈ രേഖയിലേക്ക് ചേർക്കും.',
    'append': 'അവസാനം ചേർക്കുക',
    'replace': 'പകരം വയ്ക്കുക',
    'appendToText': 'വാചകത്തിന്റെ അവസാനം ചേർക്കുക',
    'replaceText': 'വാചകം പകരം വയ്ക്കുക',
    'uploadChoiceBody':
        '“{name}” എന്ന ഫയലിൽ {chars} അക്ഷരങ്ങളുണ്ട്. ഈ രേഖയുടെ അവസാനം ചേർക്കണോ, അതോ നിലവിലെ വാചകത്തിന് പകരം വയ്ക്കണോ?',
    'textAdded': 'ഫയലിൽ നിന്ന് വാചകം ചേർത്തു',
    'textReplaced': 'ഫയലിൽ നിന്ന് വാചകം പകരം വച്ചു',
    'readingFile': 'ഫയൽ വായിക്കുന്നു…',
    'pdfNoTextTitle': 'ഈ PDF-ൽ വായിക്കാവുന്ന വാചകമില്ല',
    'pdfNoTextBody':
        'ഈ PDF സ്കാൻ ചെയ്ത ചിത്രങ്ങളാകാം, അല്ലെങ്കിൽ അതിലെ വാചകം Folio-യ്ക്ക് ഇപ്പോൾ വായിക്കാനാവാത്ത രീതിയിൽ സൂക്ഷിച്ചിരിക്കാം. പകരം Edit PDF-ൽ തുറക്കാം.',
    'openInEditPdf': 'Edit PDF-ൽ തുറക്കുക',
    'docUnsupported':
        'പഴയ .doc ഫയലുകൾ പിന്തുണയ്ക്കുന്നില്ല. .docx അല്ലെങ്കിൽ PDF ആയി സംരക്ഷിച്ച് വീണ്ടും ശ്രമിക്കുക.',
    'fileTypeUnsupported':
        'ഈ തരം ഫയൽ വാചകമായി ചേർക്കാനാവില്ല. TXT, Markdown, JSON, PDF അല്ലെങ്കിൽ DOCX ശ്രമിക്കുക.',
    'fileEmpty': 'ആ ഫയലിൽ ചേർക്കാൻ വാചകമില്ല',
    'insertHeading': '# തലക്കെട്ട്',
    'insertQuote': '> ഉദ്ധരണി',
    'insertList': '- പട്ടിക',
    'insertBreak': '--- വിഭജനം',
    'bold': 'കടുപ്പം',
    'italic': 'ചരിവ്',
    'markdownShortcuts': 'Markdown കുറുക്കുവഴികൾ രൂപപ്പെടുത്തുക',
    'textHelp':
        'എഴുതുക എന്ന രീതിയിൽ വാചകം തിരുത്തുക. Markdown കുറുക്കുവഴികൾ പ്രവർത്തനക്ഷമമായിരിക്കുമ്പോൾ # തലക്കെട്ടുകൾ, > ഉദ്ധരണികൾ, - പട്ടികകൾ, --- പേജ് വിഭജനങ്ങൾ, **കടുപ്പം**, *ചരിവ്*, [കണ്ണികൾ](https://…) എന്നിവ തിരിച്ചറിയും.',
    'wordsChars': '{words} വാക്കുകൾ · {chars} അക്ഷരങ്ങൾ',
    'wordsCharsPages': '{words} വാക്കുകൾ · {chars} അക്ഷരങ്ങൾ · {pages} പേജുകൾ',
    'themes': 'പ്രമേയങ്ങൾ',
    'theme0': 'എഡിറ്റോറിയൽ',
    'theme1': 'അർധരാത്രി',
    'theme2': 'സസ്യശാസ്ത്രം',
    'theme3': 'ആധുനികം',
    'bodyFont': 'ഉള്ളടക്ക ഫോണ്ട്',
    'titleHeadings': 'തലക്കെട്ടും ഉപതലക്കെട്ടുകളും',
    'matchBody': 'ഉള്ളടക്കത്തിന് അനുസരിച്ച്',
    'custom': 'ഇഷ്ടാനുസൃതം',
    'addCustomFont': 'ഇഷ്ടാനുസൃത ഫോണ്ട് ചേർക്കുക (TTF/OTF)',
    'chooseFontFile': 'TTF അല്ലെങ്കിൽ OTF ഫോണ്ട് ഫയൽ തിരഞ്ഞെടുക്കുക',
    'fontImportFailed': 'ഫോണ്ട് ഇറക്കുമതി പരാജയപ്പെട്ടു: {e}',
    'templates': 'മാതൃകകൾ',
    'preset0': 'കവിത',
    'preset1': 'ലേഖനം',
    'preset2': 'രാത്രി കുറിപ്പുകൾ',
    'preset3': 'തോട്ടക്കുറിപ്പ്',
    'template': 'മാതൃക',
    'saveDesignTemplate': 'രൂപകൽപ്പന മാതൃകയായി സംരക്ഷിക്കുക',
    'saveCurrentDesignTemplate': 'നിലവിലെ രൂപകൽപ്പന മാതൃകയായി സംരക്ഷിക്കുക',
    'templateName': 'മാതൃകയുടെ പേര്',
    'malayalamFallback': 'മലയാളം പകരം ഫോണ്ട്',
    'serif': 'സെരിഫ്',
    'sans': 'സാൻസ്',
    'textSize': 'വാചക വലുപ്പം',
    'lineSpacing': 'വരികൾക്കിടയിലെ അകലം',
    'paragraphSpacing': 'ഖണ്ഡികകൾക്കിടയിലെ അകലം',
    'headingScale': 'തലക്കെട്ട് അനുപാതം',
    'alignment': 'വിന്യാസം',
    'left': 'ഇടത്',
    'center': 'മധ്യം',
    'right': 'വലത്',
    'colors': 'നിറങ്ങൾ',
    'paper': 'കടലാസ്',
    'ink': 'മഷി',
    'accent': 'പ്രധാന നിറം',
    'customHex': 'ഇഷ്ടാനുസൃത HEX',
    'enterColour': '#ED5325 പോലൊരു നിറം നൽകുക',
    'contrastGood': 'വാചക വ്യത്യാസം {ratio}:1 — നല്ലത്',
    'contrastLow':
        'വാചക വ്യത്യാസം {ratio}:1 — 4.5:1 അല്ലെങ്കിൽ അതിൽ കൂടുതൽ ശ്രമിക്കുക',
    'paperSize': 'കടലാസ് വലുപ്പം',
    'formatA4': 'A4',
    'formatA5': 'A5',
    'formatLetter': 'ലെറ്റർ',
    'formatLegal': 'ലീഗൽ',
    'formatBook': 'പുസ്തകം',
    'formatPhone': 'ഫോൺ',
    'orientation': 'ദിശ',
    'portrait': 'നെടുകെ',
    'landscape': 'കുറുകെ',
    'pageMargins': 'പേജ് അരികുകൾ',
    'includeCover': 'കവർ ഉൾപ്പെടുത്തുക',
    'enableCoverPhoto': 'ചിത്രം ചേർക്കാൻ കവർ പ്രവർത്തനക്ഷമമാക്കുക',
    'artwork': 'കലാസൃഷ്ടി',
    'mountains': 'മലനിരകൾ',
    'plain': 'ലളിതം',
    'photoFull': 'ചിത്രം — മുഴുവൻ പശ്ചാത്തലം',
    'photoLower': 'ചിത്രം — താഴത്തെ പകുതി',
    'customCoverImage': 'ഇഷ്ടാനുസൃത കവർ ചിത്രം',
    'uploadCoverImage': 'കവർ ചിത്രം ചേർക്കുക',
    'replaceCoverImage': 'കവർ ചിത്രം മാറ്റുക',
    'remove': 'നീക്കുക',
    'imageTooLarge': 'ചിത്രം വളരെ വലുതാണ് (12 MB-യിൽ കൂടുതൽ)',
    'dragCoverHint':
        'സ്ഥാനം മാറ്റാൻ മുൻകാഴ്ചയിൽ കവർ വലിക്കുക, അല്ലെങ്കിൽ സ്ലൈഡറുകൾ ഉപയോഗിക്കുക.',
    'photoScale': 'ചിത്രത്തിന്റെ വലുപ്പം',
    'photoX': 'ചിത്രത്തിന്റെ X സ്ഥാനം',
    'photoY': 'ചിത്രത്തിന്റെ Y സ്ഥാനം',
    'cropLeft': 'ഇടത് മുറിക്കുക',
    'cropRight': 'വലത് മുറിക്കുക',
    'cropTop': 'മുകളിൽ മുറിക്കുക',
    'cropBottom': 'താഴെ മുറിക്കുക',
    'darkOverlay': 'ഇരുണ്ട പാളി',
    'resetPhotoEditing': 'ചിത്ര തിരുത്തൽ പഴയപടിയാക്കുക',
    'title': 'തലക്കെട്ട്',
    'subtitle': 'ഉപതലക്കെട്ട്',
    'author': 'രചയിതാവ്',
    'titleSize': 'തലക്കെട്ട് വലുപ്പം',
    'position': 'സ്ഥാനം',
    'headerFooter': 'മുകളിലെ വരിയും താഴത്തെ വരിയും',
    'runningHeader': 'മുകളിലെ വരി',
    'footer': 'താഴത്തെ വരി',
    'templateTokensHint': '{title}, {author}, {page}, {pages} എന്നിവ ഉപയോഗിക്കുക.',
    'pageNumbers': 'പേജ് നമ്പറുകൾ',
    'dividerLines': 'വിഭജന വരകൾ',
    'firstPageNumber': 'ആദ്യ പേജ് നമ്പർ',
    'headerFooterSize': 'മുകളിലെ/താഴത്തെ വരി വലുപ്പം',
    'backUpCurrentProject': 'നിലവിലെ പദ്ധതി ബാക്കപ്പ് ചെയ്യുക (.folio.json)',
    'restoreFolioProject': 'Folio പദ്ധതി പുനഃസ്ഥാപിക്കുക',
    'restoredToLibrary': '“{title}” ലൈബ്രറിയിലേക്ക് പുനഃസ്ഥാപിച്ചു',
    'restoreFailed': 'പുനഃസ്ഥാപിക്കൽ പരാജയപ്പെട്ടു: {e}',
    'appearance': 'രൂപഭാവം',
    'system': 'സിസ്റ്റം',
    'light': 'വെളിച്ചം',
    'dark': 'ഇരുട്ട്',
    'language': 'ആപ്പ് ഭാഷ',
    'customFonts': 'ഇഷ്ടാനുസൃത ഫോണ്ടുകൾ',
    'noCustomFonts': 'ഇതുവരെ ഇഷ്ടാനുസൃത ഫോണ്ടുകളില്ല',
    'importFontHint': 'രൂപകൽപ്പനയിൽ ഉപയോഗിക്കാൻ TTF/OTF ഇറക്കുമതി ചെയ്യുക',
    'font': 'ഫോണ്ട്',
    'availableInDesign': 'രൂപകൽപ്പനയിൽ ലഭ്യമാണ്',
    'addCustomFontShort': 'ഇഷ്ടാനുസൃത ഫോണ്ട് ചേർക്കുക',
    'fontAdded': 'ഫോണ്ട് ചേർത്തു — രൂപകൽപ്പനയിൽ തിരഞ്ഞെടുക്കുക',
    'noSavedTemplates': 'സംരക്ഷിച്ച മാതൃകകളില്ല',
    'saveTemplateHint': 'ഏതെങ്കിലും രേഖയിലെ രൂപകൽപ്പനയിൽ നിന്ന് സംരക്ഷിക്കുക',
    'about': 'കുറിച്ച്',
    'aboutVersion':
        'പതിപ്പ് 1.4.0 · {docs} രേഖകൾ · ഓഫ്‌ലൈൻ\nഫോണ്ടുകൾ: Lora, DM Sans, Noto Malayalam (SIL OFL 1.1)',
    'openSourceLicenses': 'ഓപ്പൺ സോഴ്‌സ് അനുമതികൾ',
    'viewOnboarding': 'ആമുഖം വീണ്ടും കാണുക',
    'aboutDeveloper': 'ഡെവലപ്പറെക്കുറിച്ച്',
    'developerOfFolio': 'Folio-യുടെ ഡെവലപ്പർ',
    'website': 'വെബ്സൈറ്റ്',
    'linkCopied': 'കണ്ണി പകർത്തി',
    'buyMeCoffee': 'Buy Me a Coffee',
    'changingLanguage': 'ഭാഷ മാറ്റുന്നു',
    'systemMode': 'സിസ്റ്റം മോഡ്',
    'lightMode': 'പ്രകാശ മോഡ്',
    'darkMode': 'ഇരുണ്ട മോഡ്',
    'exportQuality': 'കയറ്റുമതി ഗുണനിലവാരം',
    'exportQualityHint':
        'അച്ചടിക്കാവുന്ന PDF-യുടെയും അച്ചടിയുടെയും റെസല്യൂഷൻ. DPI കൂടുന്തോറും പേജുകൾ വ്യക്തമാകും, ഫയൽ വലുതാകും, കയറ്റുമതി മന്ദഗതിയിലാകും.',
    'quality150': 'സാധാരണ',
    'quality200': 'ഉയർന്നത്',
    'quality300': 'അച്ചടി',
    'quality400': 'പരമാവധി',
    'linkOpenFailed': 'കണ്ണി തുറക്കാനായില്ല',
    'skip': 'ഒഴിവാക്കുക',
    'next': 'അടുത്തത്',
    'getStarted': 'തുടങ്ങുക',
    'onboardingTitle0': 'മനോഹരമായി എഴുതുക',
    'onboardingBody0':
        'ഇംഗ്ലീഷിലും മലയാളത്തിലും രേഖകൾ സൃഷ്ടിക്കുക. എല്ലാം നിങ്ങളുടെ ഫോണിൽ മാത്രം സ്വയമേവ സംരക്ഷിക്കപ്പെടും.',
    'onboardingTitle1': 'കവർ രൂപകൽപ്പന ചെയ്യുക',
    'onboardingBody1':
        'പ്രമേയങ്ങൾ, ഫോണ്ടുകൾ, പേജ് വലുപ്പം, സ്ഥാനവും വലുപ്പവും മുറിക്കലും ക്രമീകരിക്കാവുന്ന കവർ ചിത്രം — അച്ചടിക്കുന്നതുപോലെ തന്നെ.',
    'onboardingTitle2': 'PDF തിരുത്തുകയും കയറ്റുമതി ചെയ്യുകയും ചെയ്യുക',
    'onboardingBody2':
        'പേജുകൾ പുനഃക്രമീകരിക്കാനും കുറിപ്പുകൾ ചേർക്കാനും ഏത് PDF-യും തുറക്കുക. അച്ചടിക്കാവുന്ന PDF, തിരയാവുന്ന PDF എന്നിവ കയറ്റുമതി ചെയ്യുക, അല്ലെങ്കിൽ നേരിട്ട് അച്ചടിക്കുക.',
    'pdfNoPages': 'ഈ PDF-ൽ പേജുകളില്ല',
    'pdfAtLeastOnePage': 'PDF-ന് കുറഞ്ഞത് ഒരു പേജെങ്കിലും വേണം',
    'deletePageTitle': '{n}-ാം പേജ് ഇല്ലാതാക്കണോ?',
    'deletePageBody':
        'ഈ പ്രവർത്തന പകർപ്പ് മാത്രമേ മാറൂ. നിങ്ങളുടെ യഥാർത്ഥ ഫയൽ തൊടില്ല.',
    'pageComposeFailed': 'പേജ് തയ്യാറാക്കാനായില്ല',
    'exportEditedCopy': 'തിരുത്തിയ പകർപ്പ് കയറ്റുമതി ചെയ്യുക',
    'saveEditedPdf': 'തിരുത്തിയ PDF സംരക്ഷിക്കുക (പേജ് ചിത്രങ്ങൾ)',
    'shareEditedPdf': 'തിരുത്തിയ PDF പങ്കിടുക (പേജ് ചിത്രങ്ങൾ)',
    'couldNotOpenPdfBody': 'ഈ PDF തുറക്കാനായില്ല.\n{e}',
    'previousPage': 'മുമ്പത്തെ പേജ്',
    'nextPage': 'അടുത്ത പേജ്',
    'rotatePage': 'പേജ് തിരിക്കുക',
    'movePageEarlier': 'പേജ് മുമ്പിലേക്ക് മാറ്റുക',
    'movePageLater': 'പേജ് പിന്നിലേക്ക് മാറ്റുക',
    'deletePage': 'പേജ് ഇല്ലാതാക്കുക',
    'view': 'കാണുക',
    'draw': 'വരയ്ക്കുക',
    'highlight': 'പ്രധാനമാക്കുക',
    'clear': 'മായ്ക്കുക',
    'insert': 'ചേർക്കുക',
    'format': 'രൂപപ്പെടുത്തുക',
    'tools': 'ഉപകരണങ്ങൾ',
    'heading1': 'തലക്കെട്ട് 1',
    'heading2': 'തലക്കെട്ട് 2',
    'heading3': 'തലക്കെട്ട് 3',
    'underline': 'അടിവര',
    'strikethrough': 'വെട്ടിവര',
    'quote': 'ഉദ്ധരണി',
    'bulletList': 'ബുള്ളറ്റ് പട്ടിക',
    'numberedList': 'അക്കപ്പട്ടിക',
    'textColour': 'വാചക നിറം',
    'sizeSmall': 'ചെറുത്',
    'sizeNormal': 'സാധാരണം',
    'sizeLarge': 'വലുത്',
    'sizeExtraLarge': 'അതിവലുത്',
    'pageBreak': 'പേജ് വിഭജനം',
    'sectionBreak': 'വിഭാഗ വിഭജനം',
    'chapterBreak': 'അധ്യായ വിഭജനം',
    'findReplace': 'കണ്ടെത്തി പകരം വയ്ക്കുക',
    'find': 'കണ്ടെത്തുക',
    'replaceWith': 'പകരം വയ്ക്കേണ്ടത്',
    'addText': 'ചേർക്കേണ്ട വാചകം',
    'matchCase': 'അക്ഷരരൂപം പൊരുത്തപ്പെടുത്തുക',
    'wholeWord': 'മുഴുവൻ വാക്ക്',
    'previous': 'മുമ്പത്തേത്',
    'addBefore': 'മുമ്പിൽ ചേർക്കുക',
    'addAfter': 'ശേഷം ചേർക്കുക',
    'one': 'ഒന്ന്',
    'allExcept': 'ഒഴികെ എല്ലാം',
    'matchesCount': '{n} പൊരുത്തങ്ങൾ',
    'matchOf': '{y}-ൽ {x}',
    'noMatches': 'പൊരുത്തങ്ങളില്ല',
    'skipThis': 'ഇത് ഒഴിവാക്കുക',
    'doneSkipped': 'ചെയ്തു: {n} · ഒഴിവാക്കി: {skipped}',
    'chapters': 'അധ്യായങ്ങൾ',
    'outline': 'രൂപരേഖ',
    'chunks': 'ഖണ്ഡം',
    'chapter': 'അധ്യായം',
    'untitledChapter': 'തലക്കെട്ടില്ലാത്ത അധ്യായം',
    'renameChapter': 'അധ്യായത്തിന്റെ പേര് മാറ്റുക',
    'chapterTitle': 'അധ്യായ തലക്കെട്ട്',
    'moveUp': 'മുകളിലേക്ക് മാറ്റുക',
    'moveDown': 'താഴേക്ക് മാറ്റുക',
    'chapterNewPage': 'പുതിയ പേജിൽ തുടങ്ങുക',
    'chaptersEmpty': 'അധ്യായം തുടങ്ങാൻ തലക്കെട്ട് 1 ചേർക്കുക',
    'outlineEmpty': 'തലക്കെട്ടുകൾ ഇവിടെ കാണും',
    'duplicateBlock': 'ഖണ്ഡം പകർത്തുക',
    'deleteBlock': 'ഖണ്ഡം ഇല്ലാതാക്കുക',
    'splitHere': 'ഇവിടെ വിഭജിക്കുക',
    'mergeNext': 'അടുത്തതുമായി ചേർക്കുക',
    'goToPage': 'പേജിലേക്ക് പോകുക',
    'go': 'പോകുക',
    'focusMode': 'ശ്രദ്ധാ രീതി',
    'typewriter': 'ടൈപ്പ്റൈറ്റർ സ്ക്രോൾ',
    'exitFocus': 'ശ്രദ്ധാ രീതി അവസാനിപ്പിക്കുക',
    'saveNow': 'ഇപ്പോൾ സംരക്ഷിക്കുക',
    'white': 'വെള്ള',
    'caughtUpTitle': 'എല്ലാം തയ്യാറാണ്',
    'caughtUpBody': 'എല്ലാം ഒരുങ്ങി. നിങ്ങളുടെ വാക്കുകൾ, നിങ്ങളുടെ പേജുകൾ, നിങ്ങളുടെ പുസ്തകം.',
    'continueText': 'തുടരുക',
    'chooseTheme': 'നിങ്ങളുടെ പ്രമേയം തിരഞ്ഞെടുക്കുക',
    'chooseThemeBody': 'ക്രമീകരണങ്ങളിൽ എപ്പോൾ വേണമെങ്കിലും ഇത് മാറ്റാം.',
    'appearanceUpdated': 'രൂപഭാവം മാറ്റി',
    'tourTitle0': 'പുതിയ രേഖ',
    'tourBody0': 'ഇവിടെ പുതിയ പേജ് തുടങ്ങുക.',
    'tourTitle1': 'ഇറക്കുമതി ചെയ്യുക',
    'tourBody1': 'വാചകം, Markdown, DOCX അല്ലെങ്കിൽ ബാക്കപ്പ് കൊണ്ടുവരിക.',
    'tourTitle2': 'PDF തുറക്കുക',
    'tourBody2': 'ഏത് PDF-യുടെയും പേജുകൾ മാറ്റുകയും കുറിപ്പുകൾ ചേർക്കുകയും ചെയ്യുക.',
    'tourTitle3': 'ക്രമീകരണങ്ങൾ',
    'tourBody3': 'പ്രമേയം, ഭാഷ, കയറ്റുമതി, പ്രവേശനക്ഷമത.',
    'tourTitle4': 'തിരയലും ഫിൽട്ടറുകളും',
    'tourBody4': 'രേഖകൾ, പ്രിയപ്പെട്ടവ, ഫോൾഡറുകൾ, ചവറ്റുകുട്ട എന്നിവ കണ്ടെത്തുക.',
    'writing': 'എഴുത്ത്',
    'accessibility': 'പ്രവേശനക്ഷമത',
    'utility': 'ഉപയോഗം',
    'accentColour': 'പ്രധാന നിറം',
    'appTextSize': 'ആപ്പ് വാചക വലുപ്പം',
    'reduceBlur': 'മങ്ങൽ കുറയ്ക്കുക',
    'defaultTemplate': 'സ്ഥിര മാതൃക',
    'none': 'ഒന്നുമില്ല',
    'autosave': 'സ്വയം സംരക്ഷണം',
    'autosaveInterval': 'സ്വയം സംരക്ഷണ കാലതാമസം',
    'focusDefault': 'സ്ഥിരമായി ശ്രദ്ധാ രീതി',
    'typewriterDefault': 'സ്ഥിരമായി ടൈപ്പ്റൈറ്റർ സ്ക്രോൾ',
    'markdownDefault': 'സ്ഥിരമായി Markdown കുറുക്കുവഴികൾ',
    'defaultExport': 'സ്ഥിര കയറ്റുമതി',
    'printablePdf': 'അച്ചടിക്കാവുന്ന PDF',
    'searchablePdf': 'തിരയാവുന്ന PDF',
    'defaultPageSize': 'സ്ഥിര പേജ് വലുപ്പം',
    'defaultMargin': 'സ്ഥിര അരിക്',
    'filenamePattern': 'കയറ്റുമതി ഫയൽപ്പേര്',
    'filenameTitle': 'തലക്കെട്ട്',
    'filenameTitleFolio': 'തലക്കെട്ട് - Folio',
    'filenameDateTitle': 'തീയതി + തലക്കെട്ട്',
    'largerText': 'വലിയ വാചകം',
    'highContrast': 'ഉയർന്ന വ്യത്യാസം',
    'reduceMotion': 'ചലനം കുറയ്ക്കുക',
    'reduceTransparency': 'സുതാര്യത കുറയ്ക്കുക',
    'largeTouchTargets': 'വലിയ സ്പർശ ലക്ഷ്യങ്ങൾ',
    'haptics': 'സ്പർശ പ്രതികരണം',
    'storage': 'സംഭരണം',
    'storageUsed': 'ഈ ഫോണിൽ {size} ഉപയോഗിച്ചു',
    'clearCache': 'കാഷെ മായ്ക്കുക',
    'cacheCleared': 'കാഷെ മായ്ച്ചു · {size} ഒഴിവായി',
    'backupAll': 'എല്ലാം ബാക്കപ്പ് ചെയ്യുക',
    'restoreAll': 'എല്ലാം പുനഃസ്ഥാപിക്കുക',
    'restoreAllBody':
        '{n} രേഖ(കൾ) പകർപ്പുകളായി ചേർക്കും. നിലവിലുള്ളതൊന്നും മാറ്റിയെഴുതില്ല.',
    'restoredAll': '{n} രേഖ(കൾ) പുനഃസ്ഥാപിച്ചു',
    'notLibraryBackup': 'അത് Folio ലൈബ്രറി ബാക്കപ്പല്ല',
    'replayTour': 'പര്യടനം വീണ്ടും കാണുക',
    'features': 'സവിശേഷതകൾ',
    'aboutAppBody':
        'എഴുത്തുകാർക്കുള്ള ശാന്തമായ PDF സ്റ്റുഡിയോയാണ് Folio — ഇംഗ്ലീഷും മലയാളവും, പൂർണ്ണമായും ഓഫ്‌ലൈൻ, അക്കൗണ്ട് വേണ്ട. നിങ്ങൾ പങ്കിടാത്തിടത്തോളം നിങ്ങളുടെ രേഖകൾ ഫോൺ വിട്ടുപോകില്ല.',
    'feature0': 'കണ്ടെത്തി പകരം വയ്ക്കൽ, അധ്യായങ്ങൾ, രൂപരേഖ എന്നിവയോടെ എഴുതുക',
    'feature1': 'കവറുകൾ, പ്രമേയങ്ങൾ, ഫോണ്ടുകൾ, പേജ് വിന്യാസം എന്നിവ രൂപകൽപ്പന ചെയ്യുക',
    'feature2': 'മുൻകാഴ്ചയിലേതുപോലെ തന്നെ രൂപപ്പെടുന്ന മലയാളം',
    'feature3': 'അച്ചടിക്കാവുന്നതും തിരയാവുന്നതുമായ PDF, അച്ചടി, TXT, ബാക്കപ്പ്',
    'feature4': 'PDF തിരുത്തുക: പേജുകൾ, തിരിക്കൽ, കുറിപ്പുകൾ',
    'versionLabel': 'പതിപ്പ് {v}',
  };
}
