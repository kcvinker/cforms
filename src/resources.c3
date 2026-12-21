// resources.c3 - embedded resource support for cforms builder
// Place in src\ folder. Generated app_resource_ids.c3 registers ids via addResourceId.
module cforms;

// Win32 resource APIs (kernel32 / ole32, already linked)
extern fn Handle api_FindResource(Hinstance, Lpcwstr, Lpcwstr) @cname("FindResourceW");
extern fn Handle api_LoadResource(Hinstance, Handle) @cname("LoadResource");
extern fn void* api_LockResource(Handle) @cname("LockResource");
extern fn Dword api_SizeofResource(Hinstance, Handle) @cname("SizeofResource");
extern fn Handle api_GlobalAlloc(uint, Ulongptr) @cname("GlobalAlloc");
extern fn void* api_GlobalLock(Handle) @cname("GlobalLock");
extern fn Bool api_GlobalUnlock(Handle) @cname("GlobalUnlock");
extern fn int api_CreateStreamOnHGlobal(Handle, Bool, void**) @cname("CreateStreamOnHGlobal");
extern fn Status api_GdipLoadImageFromStream(void* stream, void** image) @cname("GdipLoadImageFromStream");
extern fn void api_RtlMoveMemory(void* dst, void* src, Ulongptr len) @cname("RtlMoveMemory");

const uint RT_RCDATA_ID = 10;
const uint GMEM_MOVEABLE_ID = 0x0002;

struct ResEntry { String path; int id; }
ResEntry[128] _resEntries;
int _resCount;
String _exeIconPath;

fn Lpcwstr makeIntRes(int id) @inline
{
    return (Lpcwstr)(Ulongptr)(Word)id;
}

// Called by generated app_resource_ids.c3 @init function
fn void addResourceId(String path, int id)
{
    if (_resCount >= 128) return;
    _resEntries[_resCount].path = path;
    _resEntries[_resCount].id = id;
    _resCount++;
}

fn int findResourceId(String path)
{
    for (int i = 0; i < _resCount; i++) {
        if (_resEntries[i].path == path) return _resEntries[i].id;
    }
    return 0;
}

// Builder marker: cforms::setExeIcon("app.ico") -> embedded as ICON id 1.
// Runtime: form class icon loads id 1 automatically, see registerClass patch.
fn void setExeIcon(String iconpath)
{
    _exeIconPath = iconpath;
}

// Load icon from embedded resource if path registered, else from file.
fn Hicon loadIconResOrFile(String iconpath)
{
    int id = findResourceId(iconpath);
    if (id > 0) {
        Hicon h = api_LoadImage(app.hins, makeIntRes(id), IMAGE_ICON, 0, 0, LR_DEFAULTCOLOR);
        if (h) return h;
    }
    @pool() {
        return api_LoadImage(nullHinst, String.to_temp_utf16(iconpath)!!,
                             IMAGE_ICON, 0, 0, LIMG_FLAG);
    };
}

// Exe icon for form class: embedded id 1 if present, else default app icon.
fn Hicon loadExeIcon()
{
    Hicon h = api_LoadImage(app.hins, makeIntRes(1), IMAGE_ICON, 0, 0, LR_DEFAULTCOLOR);
    if (h) return h;
    return api_LoadIcon(nullHinst, IDI_APP);
}

// Load GDI+ image from embedded RCDATA. Returns Status, stream kept alive in *outStream.
fn Status loadGdipImageFromResource(int id, void** image, void** outStream)
{
    Handle hrsrc = api_FindResource(app.hins, makeIntRes(id), makeIntRes((int)RT_RCDATA_ID));
    if (!hrsrc) return (Status)2;
    Dword size = api_SizeofResource(app.hins, hrsrc);
    Handle hdata = api_LoadResource(app.hins, hrsrc);
    if (!hdata || size == 0) return (Status)2;
    void* data = api_LockResource(hdata);
    if (!data) return (Status)2;

    Handle hmem = api_GlobalAlloc(GMEM_MOVEABLE_ID, (Ulongptr)size);
    if (!hmem) return (Status)3;
    void* mem = api_GlobalLock(hmem);
    api_RtlMoveMemory(mem, data, (Ulongptr)size);
    api_GlobalUnlock(hmem);

    void* stream;
    int hr = api_CreateStreamOnHGlobal(hmem, 1, &stream);
    if (hr != 0 || !stream) return (Status)2;
    *outStream = stream;
    return api_GdipLoadImageFromStream(stream, image);
}
