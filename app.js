ObjC.import('Cocoa');
ObjC.import('ImageIO');
ObjC.import('PDFKit');
const app = $.NSApplication.sharedApplication;
const fm = $.NSFileManager.defaultManager;
const defaults = $.NSUserDefaults.standardUserDefaults;
const queue = [];
const rect = (x, y, w, h) => $.NSMakeRect(x, y, w, h);
let win, status, limit, results, runButton, dropButton;
let formatMenu, themeButton;
let darkMode = Boolean(defaults.boolForKey('DropConvertDarkMode'));
function applyTheme() {
    const appearance = darkMode ? $.NSAppearanceNameDarkAqua : $.NSAppearanceNameAqua;
    app.appearance = $.NSAppearance.appearanceNamed(appearance);
    themeButton.title = $(darkMode ? 'Light mode' : 'Dark mode');
}
const supported = ['png','jpg','jpeg','webp','bmp','gif','tif','tiff','pdf','txt','rtf'];
function extension(path) { return path.split('.').pop().toLowerCase(); }
function targets(path) {
    const ext = extension(path);
    if (ext === 'txt' || ext === 'rtf') return ['TXT','RTF'];
    if (ext === 'pdf') return ['JPG','PNG'];
    return ['JPG','PNG','BMP','TIFF','PDF'];
}
function updateLimit() {
    limit.enabled = formatMenu.numberOfItems > 0 && ObjC.unwrap(formatMenu.titleOfSelectedItem) === 'JPG';
}
function refresh() {
    results.string = $(queue.map(p => p.split('/').pop()).join('\n'));
    const previous = Number(formatMenu.numberOfItems) ? ObjC.unwrap(formatMenu.titleOfSelectedItem) : '';
    const choices = queue.length ? targets(queue[0]).filter(format => queue.every(path => targets(path).includes(format))) : [];
    formatMenu.removeAllItems;
    formatMenu.addItemsWithTitles($(choices));
    if (choices.includes(previous)) formatMenu.selectItemWithTitle(previous);
    runButton.enabled = choices.length > 0;
    updateLimit();
    status.stringValue = $(queue.length && !choices.length
        ? 'Clear the list and convert images and text separately.'
        : queue.length + ' queued. Copies go into Output beside each original.');
}
function add(paths) {
    let skipped = 0;
    for (const path of paths) {
        if (!supported.includes(extension(path))) { skipped++; continue; }
        if (!queue.includes(path)) queue.push(path);
    }
    refresh();
    if (skipped) status.stringValue = $(ObjC.unwrap(status.stringValue) + ' Skipped ' + skipped + ' unsupported file(s).');
}
function fit(source, cap, format) {
    if (!source || !$.CGImageSourceGetCount(source)) throw Error('Could not open image.');
    const props = ObjC.deepUnwrap($.CGImageSourceCopyPropertiesAtIndex(source, 0, null));
    let edge = Math.max(Number(props.PixelWidth), Number(props.PixelHeight));
    if (!(edge > 0)) throw Error('Invalid dimensions.');
    while (edge >= 1) {
        const options = $.NSMutableDictionary.dictionary;
        options.setObjectForKey($(true), $.kCGImageSourceCreateThumbnailFromImageAlways);
        options.setObjectForKey($(true), $.kCGImageSourceCreateThumbnailWithTransform);
        options.setObjectForKey($(edge), $.kCGImageSourceThumbnailMaxPixelSize);
        const cg = $.CGImageSourceCreateThumbnailAtIndex(source, 0, options);
        if (!cg) throw Error('Could not decode image.');
        const image = $.NSBitmapImageRep.alloc.initWithCGImage(cg);
        const w = Number(image.pixelsWide), h = Number(image.pixelsHigh);
        if (format === 'PDF') {
            const preview = $.NSImage.alloc.initWithSize($.NSMakeSize(w,h));
            preview.addRepresentation(image);
            const page = $.PDFPage.alloc.initWithImage(preview);
            const pdf = $.PDFDocument.alloc.init;
            pdf.insertPageAtIndex(page,0);
            return {data:pdf.dataRepresentation,w,h};
        }
        if (format !== 'JPG') {
            const type = {PNG:$.NSBitmapImageFileTypePNG, BMP:$.NSBitmapImageFileTypeBMP,
                TIFF:$.NSBitmapImageFileTypeTIFF}[format];
            const data = image.representationUsingTypeProperties(type,$.NSDictionary.dictionary);
            if (!data || !Number(data.length)) throw Error('Image encoding failed.');
            return {data,w,h};
        }
        const rgb = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaColorSpaceNameBytesPerRowBitsPerPixel(
            null, w, h, 8, 3, false, $.NSDeviceRGBColorSpace, 0, 0);
        $.NSGraphicsContext.saveGraphicsState;
        try {
            $.NSGraphicsContext.setCurrentContext($.NSGraphicsContext.graphicsContextWithBitmapImageRep(rgb));
            $.NSColor.whiteColor.setFill;
            $.NSRectFill(rect(0, 0, w, h));
            image.drawInRect(rect(0, 0, w, h));
        } finally { $.NSGraphicsContext.restoreGraphicsState; }
        for (const q of [92,85,76,65,52,40]) {
            const opts = $.NSMutableDictionary.dictionary;
            opts.setObjectForKey($(q / 100), $.NSImageCompressionFactor);
            const data = rgb.representationUsingTypeProperties($.NSBitmapImageFileTypeJPEG, opts);
            if (!data || !Number(data.length)) throw Error('JPEG encoding failed.');
            if (Number(data.length) < cap) return {data, w, h};
        }
        if (edge === 1) break;
        edge = Math.max(1, Math.floor(edge * 0.75));
    }
    throw Error('Limit too small for a JPG.');
}
function save(path, data, format, suffix = '') {
    const file = $.NSURL.fileURLWithPath($(path));
    const folder = file.URLByDeletingLastPathComponent.URLByAppendingPathComponent('Output');
    const error = Ref();
    if (!fm.createDirectoryAtURLWithIntermediateDirectoriesAttributesError(folder,true,null,error))
        throw Error(ObjC.unwrap(error[0].localizedDescription));
    const stem = ObjC.unwrap(file.URLByDeletingPathExtension.lastPathComponent) + suffix;
    const temp = folder.URLByAppendingPathComponent($.NSUUID.UUID.UUIDString);
    if (!data.writeToURLAtomically(temp,true)) throw Error('Could not write output.');
    try {
        for (let i = 1; ; i++) {
            const name = stem + (i === 1 ? '' : ' (' + i + ')') + '.' + format.toLowerCase();
            const dest = folder.URLByAppendingPathComponent(name);
            if (fm.moveItemAtURLToURLError(temp,dest,error)) return name;
            if (!fm.fileExistsAtPath(dest.path)) throw Error(ObjC.unwrap(error[0].localizedDescription));
        }
    } finally { fm.removeItemAtURLError(temp,null); }
}
function convertText(url, ext, format) {
    const input = $.NSData.dataWithContentsOfURL(url);
    if (!input) throw Error('Could not read document.');
    let content;
    if (ext === 'rtf') {
        content = $.NSAttributedString.alloc.initWithRTFDocumentAttributes(input,null);
    } else {
        const plain = $.NSString.alloc.initWithDataEncoding(input,$.NSUTF8StringEncoding);
        if (!plain || ObjC.unwrap(plain) === null) throw Error('TXT input must be UTF-8.');
        content = $.NSAttributedString.alloc.initWithString(plain);
    }
    if (!content || ObjC.unwrap(content.string) === null) throw Error('Could not read document.');
    if (format === 'TXT') return {data:content.string.dataUsingEncoding($.NSUTF8StringEncoding)};
    return {data:content.RTFFromRangeDocumentAttributes($.NSMakeRange(0,content.length),$.NSDictionary.dictionary)};
}
function convert() {
    const format = ObjC.unwrap(formatMenu.titleOfSelectedItem);
    const mb = Number(ObjC.unwrap(limit.stringValue).replace(',','.'));
    if (format === 'JPG') {
        if (!(mb >= 0.001 && mb <= 1000)) { status.stringValue = $('Enter a limit from 0.001 to 1000 MB.'); return; }
        defaults.setDoubleForKey(mb, 'DropConvertLimitMB');
    }
    const cap = Math.floor(mb * 1000000);
    const messages = [];
    let ok = 0;
    function report(path, result, suffix) {
        if (!result.data) throw Error('Could not encode output.');
        const name = save(path,result.data,format,suffix);
        const dims = result.w ? '   |   ' + result.w + ' × ' + result.h : '';
        messages.push(name + '   |   ' + result.data.length + ' bytes' + dims);
    }
    for (const path of queue) {
        status.stringValue = $('Converting ' + path.split('/').pop() + '…');
        win.displayIfNeeded;
        try {
            const url = $.NSURL.fileURLWithPath($(path));
            const ext = extension(path);
            if (ext === 'pdf') {
                const pdf = $.PDFDocument.alloc.initWithURL(url);
                if (!pdf || pdf.isLocked || !Number(pdf.pageCount)) throw Error('Could not open PDF.');
                for (let i=0; i<Number(pdf.pageCount); i++) {
                    const page = pdf.pageAtIndex(i);
                    const thumbnail = page.thumbnailOfSizeForBox($.NSMakeSize(1800,1800),$.kPDFDisplayBoxCropBox);
                    const source = $.CGImageSourceCreateWithData(thumbnail.TIFFRepresentation,null);
                    report(path,fit(source,cap,format),'-page-' + String(i+1).padStart(3,'0'));
                }
            } else if (format === 'TXT' || format === 'RTF') {
                report(path,convertText(url,ext,format));
            } else {
                report(path,fit($.CGImageSourceCreateWithURL(url,null),cap,format));
            }
            ok++;
        } catch (err) { messages.push(path.split('/').pop() + ' — ' + err.message); }
        results.string = $(messages.join('\n'));
    }
    status.stringValue = $('Processed ' + ok + ' of ' + queue.length + ' inputs. Copies are in Output.');
    queue.length = 0;
    formatMenu.removeAllItems;
    updateLimit();
    runButton.enabled = false;
}
ObjC.registerSubclass({name:'DropConvertButton',superclass:'NSButton',methods:{
    'draggingEntered:': {types:['NSUInteger',['id']],implementation: function() {return 1;}},
    'performDragOperation:': {types:['bool',['id']],implementation: function(sender) {
        const paths = sender.draggingPasteboard.propertyListForType($.NSFilenamesPboardType);
        if (!paths) return false;
        add(ObjC.deepUnwrap(paths)); return true;
    }}
}});
ObjC.registerSubclass({name:'DropConvertController',superclass:'NSObject',methods:{
    'pick:':{types:['void',['id']],implementation:function(){
        const panel = $.NSOpenPanel.openPanel;
        panel.allowsMultipleSelection = true;
        panel.allowedFileTypes = $(supported);
        if (Number(panel.runModal) === 1) {
            const paths = [];
            for (let i=0; i<Number(panel.URLs.count); i++) paths.push(ObjC.unwrap(panel.URLs.objectAtIndex(i).path));
            add(paths);
        }
    }},
    'toggleTheme:':{types:['void',['id']],implementation:function(){
        darkMode = !darkMode;
        defaults.setBoolForKey(darkMode,'DropConvertDarkMode');
        applyTheme();
    }},
    'clear:':{types:['void',['id']],implementation:function(){ queue.length = 0; refresh(); }},
    'formatChanged:':{types:['void',['id']],implementation:updateLimit},
    'convert:':{types:['void',['id']],implementation:convert},
    'windowWillClose:':{types:['void',['id']],implementation:function(){app.terminate(null);}}
}});
const controller = $.DropConvertController.alloc.init;
function label(text, frame, size) {
    const view = $.NSTextField.labelWithString($(text));
    view.frame = frame;
    view.font = $.NSFont.systemFontOfSize(size);
    win.contentView.addSubview(view);
    return view;
}
app.setActivationPolicy($.NSApplicationActivationPolicyRegular);
win = $.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer(rect(0,0,580,458),7,2,false);
win.title = $('DropConvert');
win.delegate = controller;
win.backgroundColor = $.NSColor.windowBackgroundColor;
const heading = label('DropConvert',rect(24,397,398,39),28);
heading.font = $.NSFont.boldSystemFontOfSize(28);

themeButton = $.NSButton.buttonWithTitleTargetAction('Dark mode',controller,'toggleTheme:');
themeButton.frame = rect(452,400,104,31);
themeButton.setAccessibilityLabel('Switch color theme');
win.contentView.addSubview(themeButton);
applyTheme();

const dropSurface = $.NSBox.alloc.initWithFrame(rect(24,285,532,96));
dropSurface.boxType = $.NSBoxCustom;
dropSurface.borderType = $.NSLineBorder;
dropSurface.cornerRadius = 8;
dropSurface.borderWidth = 1;
dropSurface.borderColor = $.NSColor.separatorColor;
dropSurface.fillColor = $.NSColor.controlBackgroundColor;
win.contentView.addSubview(dropSurface);
const dropTitle = label('Drop files here',rect(26,335,528,23),17);
dropTitle.alignment = $.NSTextAlignmentCenter;
dropTitle.font = $.NSFont.boldSystemFontOfSize(17);
const dropHint = label('or click to browse',rect(26,312,528,19),13);
dropHint.alignment = $.NSTextAlignmentCenter;
dropHint.textColor = $.NSColor.secondaryLabelColor;
dropButton = $.DropConvertButton.alloc.initWithFrame(rect(24,285,532,96));
dropButton.title = $('');
dropButton.bordered = false;
dropButton.setAccessibilityLabel('Drop files here or browse for files');
dropButton.target = controller;
dropButton.action = 'pick:';
dropButton.registerForDraggedTypes($([$.NSFilenamesPboardType]));
win.contentView.addSubview(dropButton);

label('Save as',rect(24,240,62,24),14);
formatMenu = $.NSPopUpButton.alloc.initWithFramePullsDown(rect(84,238,80,27),false);
formatMenu.setAccessibilityLabel('Output format');
formatMenu.target = controller;
formatMenu.action = 'formatChanged:';
win.contentView.addSubview(formatMenu);
label('Limit (MB)',rect(182,240,70,24),14);
limit = $.NSTextField.alloc.initWithFrame(rect(252,240,58,25));
limit.setAccessibilityLabel('JPG size limit in MB');
limit.stringValue = $(String(Number(defaults.doubleForKey('DropConvertLimitMB')) || 2));
win.contentView.addSubview(limit);
updateLimit();
const clearButton = $.NSButton.buttonWithTitleTargetAction('Clear',controller,'clear:');
clearButton.frame = rect(326,235,76,34);
win.contentView.addSubview(clearButton);
runButton = $.NSButton.buttonWithTitleTargetAction('Convert',controller,'convert:');
runButton.frame = rect(438,235,118,34);
runButton.keyEquivalent = $('\r');
runButton.enabled = false;
win.contentView.addSubview(runButton);

const filesLabel = label('Files',rect(24,200,532,22),14);
filesLabel.font = $.NSFont.boldSystemFontOfSize(14);
const scroll = $.NSScrollView.alloc.initWithFrame(rect(24,53,532,142));
scroll.hasVerticalScroller = true;
scroll.borderType = 1;
results = $.NSTextView.alloc.initWithFrame(rect(0,0,510,142));
results.textContainerInset = $.NSMakeSize(7,6);
results.editable = false;
results.setAccessibilityLabel('Files and conversion results');
scroll.documentView = results;
win.contentView.addSubview(scroll);
status = label('Copies go into Output beside each original.',rect(24,17,532,26),12);
status.textColor = $.NSColor.secondaryLabelColor;
const menu = $.NSMenu.alloc.init;
const item = $.NSMenuItem.alloc.init;
menu.addItem(item);
const submenu = $.NSMenu.alloc.init;
submenu.addItemWithTitleActionKeyEquivalent('Quit DropConvert','terminate:','q');
item.submenu = submenu;
app.mainMenu = menu;
win.center;
win.makeKeyAndOrderFront(null);
app.activateIgnoringOtherApps(true);
const notice = $.NSAlert.alloc.init;
notice.messageText = $('Where converted files go');
notice.informativeText = $('Converted files go into an Output folder next to each original file.');
notice.addButtonWithTitle('OK');
notice.runModal;
app.run;
