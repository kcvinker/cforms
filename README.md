# cforms
A simple GUI library for C3 programming language, based on Win32 API

# Control List
Button, Calendar, CheckBox, ComboBox, DateTimePicker, GroupBox, Label, ListBox, TextBox NumberPicker (Updown Control), PictureBox, ProgressBar, RadioButton, TrackBar, TreeView, MenuBar, TrayIcon

## License
This project is licensed under the MIT License.

## How to use
1. Download or clone repo.
2. Find **make_cforms.bat** and run it. It will generate the **cforms.exe** build tool for your projects.
3. You can run/build your code with **cforms.exe**.

### Build Tool Options
- `cforms app.c3 -run` - debug build and run, console visible for print output
- `cforms app.c3 -build` - release build, no console window
- `cforms app.c3 -build "-of=MyApp.exe"` - custom output name (Note: quotes around -of= needed in PowerShell; in cmd unquoted also works.)
- `cforms app.c3 -run -df="--validation=strict"` - pass extra flags to c3c

### Resource embedding
    - Icons and images used in code are embedded into the exe automatically. Write the file path as usual, e.g. `newPictureBox(..., "gbil.jpg")`, `newTrayIcon(..., "winforms-icon.ico")`, and make sure the files appropriate paths. No `.rc` or `.res` files to write or edit.
    - `cforms::setExeIcon("cforms.ico");` sets both the exe icon in Explorer and the taskbar / Alt+Tab icon.
    - A manifest is embedded automatically, so apps get the native Windows theme with no extra files.
    - Single exe output, no resource files needed at runtime.
    
### Copy mode and shared mode
    - **Copy mode:** `src/` folder next to your `app.c3`. Builder detects it and uses that copy.
    - **Shared mode:** no `src/` folder in the project. Builder uses the library next to `cforms.exe`. Requires the `cforms.exe` folder in PATH, which `make_cforms.bat` can add for you.
    - Mode is detected automatically from the folder layout. No flag or setting needed.
    - Generated files (`app.rc`, `app.manifest`, `resource_ids.c3` in shared mode) are maintained by the builder. Do not edit them.
    
### Notes
    - `cforms.exe` is not shipped in the repo. Run `make_cforms.bat` once after downloading to build it.
    - If a resource file is missing next to your source file, the build stops with the full path of the missing file.

# Screenshots

![image](cfsc.jpg)


# Code sample

```c#
module main;
import cforms;
// import std::io;

//F:\Work Folder\Ripped_Files

Form* frm;
Button* b1;
Button* b2;
Button* b3;
Calendar* cal;
Label* lb;
TextBox* tb;
ComboBox* cmb;
CheckBox* cb;
RadioButton* rb1;
RadioButton* rb2;
ListBox* lbx;
DateTimePicker* dtp;
NumberPicker* np1;
NumberPicker* np2;
PictureBox* pbx;
ProgressBar* pb;
TrackBar* tk;
TreeView* tv;
GroupBox* gb;
ListView* lv;
int cntr = 1;
Timer* tm;
TrayIcon* ti;
// String exePath;
fn void makeWindow()
{
	frm = cforms::newForm("Cforms gui library", width:1050, height:600);	
	frm.enablePrintPoint(); // To print x,y cordinates when we click on form. It's handy in design time.
	// frm.createHandle();
	

	 
	//Add a tray icon for our program
	ti = cforms::newTrayIcon("cforms sample tray icon!", "cforms.ico");
	ti.onLeftMouseDown = fn(c, e) => cforms::print("left mouse down on tray");
	ti.addContextMenu(false, TrayMenuTrigger.ANY_CLICK, "Button", "|", "CheckBox", "Label");
	ti.contextMenu.menus(0).onClick = fn(c,e) => cforms::print("Button menu selected from tray");

	// Let's add a timer. 400 is the ticking interval in ms.
	// onTimerTick is the tick event handler
	tm = frm.addTimer(400, &onTimerTick);

	// Now add a MenuBar
	MenuBar* mb = frm.addMenubar("Windows", "Linux", "MacOS", "ReactOS");
	mb.nativeStyle = false; // Use custom font and color.
	mb.menus("Windows").addItems("Windows8",  "Windows10", "|", "Windows11" );
	mb.menus("Linux").addItems("Debian",  "Fedora", "Ubuntu" );
	mb.menus(0).menus("Windows11").onClick = &onMenuClick;

	// // Now add some buttons. This one will look like a normal .net button.
	b1 = cforms::newButton(frm, "Normal Btn", 10, 10);
	b1.onClick = &btnClick;	


	// This is a flat colored button. 
	b2 = cforms::newButton(frm, "Flat Color", b1.right() + 10, 10);
	// b2.onMouseClick = &btnClick2;
	b2.setBackColor(0xFFC349);
	b2.onClick = &onB2Click;

	// This is a gradient button.
	b3 = cforms::newButton(frm, "Gradient", b2.right() + 10, 10);
	//b3.setGradientColor(0xeeef20, 0x70e000, true); 
	b3.setGradientColor(0xeeef20, 0x70e000, true); 

 
	// Finally we are creating a Calendar.
	cal = cforms::newCalendar(frm, 750, 50);

	//Now, add a combo box and items.
	cmb = cforms::newComboBox(frm, b3.right() + 10, 10, enableInput: true);
	// cmb = cforms::newComboBox(frm, 10, 10);
	cmb.addItems("Windows", "Linux", "MacOS", "ReactOS");
	cmb.addItem(cforms::toStr(789)); 
	cmb.onMouseEnter = fn(c, e) => cforms::print("Mouse entered on Combo");
	cmb.onMouseLeave = fn(c, e) => cforms::print("Mouse leaved from Combo");
	cmb.onMouseHover = fn(c, e) => cforms::print("Mouse hovered in Combo");
	// Date time picker.
	dtp = cforms::newDateTimePicker(frm, cmb.right() + 10, 10);


	// Now a group box and set the forecolor.
	gb = cforms::newGroupBox(frm,"Compiler Options", 10, 50, height:150);
	// gb.setLineColor(0x000000);
	// gb.setBackColor(0xE639AA);
	// gb.inheritStyle = true;
	// gb.setForeColor(0xE63946);
	
	// gb.setForeColor(0x007f5f);	
	// gb.onMouseEnter = fn(c, e) => cforms::print("Mouse entered on GroupBox");
	// gb.onMouseLeave = fn(c, e) => cforms::print("Mouse leaved from GroupBox");
	// gb.onMouseHover = fn(c, e) => cforms::print("Mouse hovered in GroupBox");

	// Two check boxes inside the group box.
	cb = cforms::newCheckBox(gb, "Threads On", 10, 30);
	CheckBox* cb2 = cforms::newCheckBox(gb, "Hints Off", 10, 64);	


	GroupBox* gb2 = cforms::newGroupBox(frm,"Output Options", 10, gb.bottom() + 10, height:140);
	gb2.setFont("Verdana", 12, FontWeight.BOLD);
	// gb2.enablePrintPoint();
	CheckBox* cb3 = cforms::newCheckBox(gb, "Benchmark", 10, 100);

	// Radio buttons inside the group box.
	rb1 = cforms::newRadioButton(gb2, "Console App", 10, 30);
	rb2 = cforms::newRadioButton(gb2, "Gui App", 10, 65);
	// RadioButton* rb3 = cforms::newRadioButton(gb2, "Gui App", 10, 95);

	np1 = cforms::newNumberPicker(frm, 882, 317);
	np1.onMouseEnter = fn(c, e) => cforms::print("Mouse entered on Numpick");
	np1.onMouseLeave = fn(c, e) => cforms::print("Mouse leaved from Numpick");
	np1.setBackColor(0xddAA45);	

	Label* lb2 = cforms::newLabel(gb2, "Optimize", 10, 100);
	np2 = cforms::newNumberPicker(gb2, 100, 100, btnLeft:true);
	np2.setBackColor(0xcdb4db);	

	// Let's create a List box and add some items.
	lbx = cforms::newListBox(frm, gb.right() + 10, b1.bottom() + 10);
	lbx.addItems("Windows", "MacOS", "Linux", "ReactOS");

	// This is how we create a ListView.
	lv = cforms::newListView(frm, lbx.right() + 10, b3.bottom() + 10, width:330, height:150);
	
	// Add three columns.
	lv.addColumns("Windows", "Linux", "MacOS");

	// Now add some items as rows. This is actually one item and it's subitems.
	lv.addRow("Win7", "openSUSE", "Mojave");
	lv.addRow("Win8", "Debian", "Catalina");
	lv.addRow("Win10", "Fedora", "Big Sur");
	lv.addRow("Win11", "Ubuntu", "Monterey");

	// Let's add a context menu to ListView.
	lv.addContextMenu("Windows", "|", "Linux", "MacOS");
	lv.contextMenu.nativeStyle = false;
	lv.contextMenu.menus(0).onClick = &onMenuClick;
	lv.contextMenu.menus(2).onClick = fn(c,e) => ti.destroy();

	// Now, we are adding a PictureBox with lerno's image created by Gemini.
	pbx = cforms::newPictureBox(frm, 245, 226, 400, 225, "c3cl.png", PictureSizeMode.STRETCH);
	// pbx.onMouseEnter = fn(c, e) => cforms::print("Mouse entered on pbox");
	// pbx.onMouseLeave = fn(c, e) => cforms::print("Mouse leaved from pbox");

	//Now a ProgressBar with showing percentage 
	pb = cforms::newProgressBar(frm, 15, 465);
	pb.showPercentage = true;

	// Let's create TextBox now.
	tb = cforms::newTextBox(frm, "Enter some text", 700, 10);

	// AWe are creating a TrackBar.
	tk = cforms::newTrackBar(frm, 14, 380, evtFn: &onTrackChange );	

	// This is our TreeView with 3 main nodes.
	tv = cforms::newTreeView(frm, 660, 270, height:200);
	tv.addNodeWithChilds("Windows", "Vista", "Win7", "Win8", "Win10", "Win11");	
    tv.addNodeWithChilds("MacOS", "Mountain Lion", "Mavericks", "Catalina", "Big Sur", "Monterey");
    tv.addNodeWithChilds("Linux", "RedHat", "Mint", "Ubuntu", "Debian", "Kali");

	// Everything is ready, now we are showing our form.

	frm.show(); 
}


fn int main(String[] args) 
{
	cforms::setExeIcon("cforms.ico");
	mem::@report_heap_allocs_in_scope () {		
		makeWindow(); 
		return 0;
	};
}

fn void frmOnMouseDown(any f, MouseEventArgs* e) {
	// frm.printPoint(e);
	// ti.showBalloon("My Balloon", "See this balloon message", 
	// 				3500, noSound: true, icon : BalloonIcon.WARNING);
	// ti.updateIcon("D:\\Icons\\Dakirby309-Windows-8-Metro-Web-Microsoft-Store-Metro.ico");
}

fn void frmMouseDown(any c, MouseEventArgs* e) {
	cforms::cptf("Mouse hovered %d, %d \n", e.x, e.y);
}

fn void onB2Click(any s, EventArgs* e){
	cforms::ptf("Button pressed gb style %s", gb.style);
	gb.setText("Just change");
	// tm.start();
	// ti.showBalloon("My Balloon", "this message has sound", 3500);
}

fn void onTimerTick(any f, EventArgs* e) {
	cforms::print("Timer ticked...");
}

fn void btnClick(any c, EventArgs* e) {	
	String inf = "D:\\Work\\Shashikumar\\2023\\Jack Ryan";
	String tf = "Text Files|*.txt|Doc Files|*.docx";

	cforms::@newFileOpenDialog("Testing fod", inf; FileOpenDialog* fod) {
		fod.setFilters(tf);
		fod.showDialog(frm.handle);
		cforms::ptf("Sel Path : %s", fod.selectedPath);
	};
}

fn void onMenuClick(any sender, EventArgs* e) {
	MenuItem* mi = (MenuItem*)sender;
	cforms::ptf("menu text (191) %s", mi.text);
}

fn void onTrackChange(any m, EventArgs* e) {
	pb.setValue(tk.value);
}
```



