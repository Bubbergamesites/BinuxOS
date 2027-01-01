#!/usr/bin/env python3
"""Makes "Try Binux" the recommended choice on the setup screen and warns before installing.
Run on the setup screen's source AFTER Kubuntu has been renamed to Binux.  Usage: patch-prompt.py SRC_DIR
Fails loudly if the screen's source has changed, so an ISO without the warning is never built."""
import sys
import xml.etree.ElementTree as ET

src = sys.argv[1]
ui = f"{src}/installerprompt.ui"
tree = ET.parse(ui)
root = tree.getroot()

def find(tag, name):
    el = root.find(f".//{tag}[@name='{name}']")
    assert el is not None, f"setup screen changed: no {tag} called {name}"
    return el

def prop(widget, name, kind, value):
    p = widget.find(f"property[@name='{name}']")
    if p is None:
        p = ET.SubElement(widget, "property", name=name)
    p.clear()
    p.set("name", name)
    ET.SubElement(p, kind).text = value

try_btn, install_btn = find("widget", "tryBinux"), find("widget", "installBinux")
for btn, size in ((try_btn, "22"), (install_btn, "16")):
    btn.find("property[@name='font']/font/pointsize").text = size

prop(try_btn, "text", "string", "  Try Binux\n  (Recommended)")
prop(try_btn, "toolTip", "string", "Run Binux from the USB stick. Your Windows and files are left as they are.")
prop(try_btn, "styleSheet", "string",
     "QPushButton { background-color: #7C3AED; color: #ffffff; border: 3px solid #D8C2FF; border-radius: 15px; }"
     "QPushButton:hover, QPushButton:focus { background-color: #8B4CF6; border-color: #ffffff; }")
prop(install_btn, "text", "string", "  Install Binux")
prop(install_btn, "toolTip", "string", "Installing can permanently erase Windows and all your files.")

warning = ET.Element("widget", {"class": "QLabel", "name": "eraseWarning"})
prop(warning, "text", "string",
     "We recommend \u201cTry Binux\u201d. It runs from the USB stick and leaves Windows alone.\n"
     "Installing can permanently erase Windows and ALL your files.")
prop(warning, "alignment", "set", "Qt::AlignCenter")
prop(warning, "wordWrap", "bool", "true")
prop(warning, "styleSheet", "string",
     "QLabel { color: #ffffff; background-color: rgba(11, 7, 20, 220); border: 2px solid #FFB020;"
     " border-radius: 12px; padding: 12px; margin: 0px 60px; font-size: 18px; }")

# the original dark text is unreadable on the dark Binux background
for name in ("translationsLabel", "WiFiLabel"):
    prop(find("widget", name), "styleSheet", "string", "QLabel { color: #F2EBFF; }")

# directly under the two buttons
layout = find("widget", "centralwidget").find("layout[@name='verticalLayout']")
items = list(layout)
row = next(i for i, el in enumerate(items) if el.find("layout[@name='horizontalLayout_2']") is not None)
item = ET.Element("item")
item.append(warning)
layout.insert(row + 1, item)
tree.write(ui, encoding="UTF-8", xml_declaration=True)

cpp = f"{src}/installerprompt.cpp"
code = open(cpp, encoding="utf-8").read()

def after(marker, addition):
    global code
    assert code.count(marker) == 1, f"setup screen changed: cannot find {marker!r}"
    code = code.replace(marker, marker + addition)

after('#include <QDBusPendingReply>\n', '#include <QMessageBox>\n')
after('    ui->setupUi(this);\n', '    ui->tryBinux->setFocus();\n')
after('void InstallerPrompt::onInstallClicked()\n{\n', '''    QMessageBox box(this);
    box.setIcon(QMessageBox::Warning);
    box.setWindowTitle(tr("Install Binux?"));
    box.setText(tr("Installing can permanently erase Windows and ALL your files on this computer."));
    box.setInformativeText(tr("We recommend trying Binux instead. If you still want to install, back up your files first."));
    QPushButton *tryInstead = box.addButton(tr("Try Binux instead (recommended)"), QMessageBox::AcceptRole);
    QPushButton *installAnyway = box.addButton(tr("Install anyway"), QMessageBox::DestructiveRole);
    QPushButton *goBack = box.addButton(tr("Go back"), QMessageBox::RejectRole);
    box.setDefaultButton(tryInstead);
    box.setEscapeButton(goBack);
    box.exec();
    if (box.clickedButton() == tryInstead) {
        onTryClicked();
        return;
    }
    if (box.clickedButton() != installAnyway) {
        return;
    }

''')
open(cpp, "w", encoding="utf-8").write(code)
print("setup screen: Try is recommended, install warning added")
