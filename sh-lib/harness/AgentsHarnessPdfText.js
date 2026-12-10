// Takes a PDF path, a first and a last page; gives the text of those pages, each ended by a form feed, or one
// `ERROR: …` line. Run as: osascript -l JavaScript <this file> <path> <first> <last>.
ObjC.import("PDFKit");
function run(argv) {
	var pdfDoc = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(argv[0]));
	if (pdfDoc.isNil()) return "ERROR: not a readable PDF: " + argv[0];
	var pageTotal = pdfDoc.pageCount, pageTexts = [];
	if (Number(argv[1]) > pageTotal) return "ERROR: pages start past the end of this PDF, which has " + pageTotal + " pages: " + argv[0];
	for (var pageNo = Number(argv[1]); pageNo <= Math.min(Number(argv[2]), pageTotal); pageNo++) pageTexts.push(ObjC.unwrap(pdfDoc.pageAtIndex(pageNo - 1).string) || "");
	return pageTexts.join("\f") + "\f";
}
