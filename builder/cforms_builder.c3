// cforms_builder.c3 - build tool for CForms GUI library
// Usage: cforms app.c3 [-run | -build] [-of=app2.exe] [-df="extra c3c flags"]
// Copy mode:   src\ folder next to app.c3
// Shared mode: src\ folder next to cforms.exe
// Project mode: project.json next to app.c3 -> c3c build, else c3c compile
module main;

import libc;
import std::io;

extern fn uint api_GetModuleFileName(void* hmod, Char16* buf, uint size) @cname("GetModuleFileNameW");

const int MAX_RES = 128;
char[MAX_RES][260] resPaths;
int[MAX_RES] resIds;
bool[MAX_RES] resIsIcon;
int resCount;
int nextId = 101;

char[1024] srcDir;      // folder of app.c3, with trailing backslash, or ""
char[260] srcBase;      // app
char[1024] libDir;      // folder containing src\, with trailing backslash
bool copyMode;
bool projectMode;

// ---------- small helpers ----------
// own string helpers, avoid ZString casts everywhere
fn int slen(char* s) { int i = 0; while (s[i]) i++; return i; }
fn void scpy(char* d, char* s) { int i = 0; while (s[i]) { d[i] = s[i]; i++; } d[i] = 0; }
fn void scat(char* d, char* s) { int i = slen(d); int j = 0; while (s[j]) { d[i] = s[j]; i++; j++; } d[i] = 0; }
fn int scmp(char* a, char* b)
{
    int i = 0;
    while (a[i] && b[i]) { if (a[i] != b[i]) return (int)a[i] - (int)b[i]; i++; }
    return (int)a[i] - (int)b[i];
}
fn char* sstr(char* h, char* n)
{
    if (!n[0]) return h;
    for (int i = 0; h[i]; i++) {
        int j = 0;
        while (n[j] && h[i + j] == n[j]) j++;
        if (!n[j]) return h + i;
    }
    return null;
}
fn char* schr(char* s, char c)
{
    for (int i = 0; s[i]; i++) if (s[i] == c) return s + i;
    return null;
}

fn void copyStr(char* dst, String s)
{
    int i = 0;
    while (i < s.len && i < 1000) { dst[i] = s[i]; i++; }
    dst[i] = 0;
}
fn bool startsWith(char* s, char* prefix)
{
    int i = 0;
    while (prefix[i]) { if (s[i] != prefix[i]) return false; i++; }
    return true;
}
fn bool endsWithI(char* s, char* suffix)
{
    int ls = (int)slen(s);
    int lf = (int)slen(suffix);
    if (lf > ls) return false;
    for (int i = 0; i < lf; i++) {
        char a = s[ls - lf + i];
        char b = suffix[i];
        if (a >= 'A' && a <= 'Z') a = (char)(a + 32);
        if (b >= 'A' && b <= 'Z') b = (char)(b + 32);
        if (a != b) return false;
    }
    return true;
}
fn bool fileExists(char* path)
{
    void* f = libc::fopen((ZString)path, "rb");
    if (f) { libc::fclose(f); return true; }
    return false;
}
fn char* readWholeFile(char* path, int* outLen)
{
    void* f = libc::fopen((ZString)path, "rb");
    if (!f) { *outLen = 0; return null; }
    libc::fseek(f, 0, 2); // SEEK_END
    long size = libc::ftell(f);
    libc::fseek(f, 0, 0);
    char* buf = (char*)libc::malloc((usz)(size + 1));
    libc::fread(buf, 1, (usz)size, f);
    libc::fclose(f);
    buf[size] = 0;
    *outLen = (int)size;
    return buf;
}
fn void writeWholeFile(char* path, char* text)
{
    void* f = libc::fopen((ZString)path, "wb");
    if (!f) { libc::printf("Cannot write %s\n", path); return; }
    libc::fwrite(text, 1, (usz)slen(text), f);
    libc::fclose(f);
}
// dir of path with trailing backslash into dst, base name without ext into base
fn void splitPath(char* path, char* dir, char* base)
{
    int len = (int)slen(path);
    int slash = -1;
    int dot = -1;
    for (int i = 0; i < len; i++) {
        if (path[i] == '\\' || path[i] == '/') slash = i;
        if (path[i] == '.') dot = i;
    }
    int dlen = slash + 1;
    for (int i = 0; i < dlen; i++) dir[i] = path[i];
    dir[dlen] = 0;
    int bstart = slash + 1;
    int bend = (dot > slash) ? dot : len;
    int j = 0;
    for (int i = bstart; i < bend; i++) { base[j] = path[i]; j++; }
    base[j] = 0;
}
fn void getExeDir(char* dst)
{
    Char16[520] wbuf;
    uint n = api_GetModuleFileName(null, &wbuf[0], 520);
    char[520] buf;
    int j = 0;
    for (uint i = 0; i < n; i++) { buf[j] = (char)wbuf[i]; j++; }
    buf[j] = 0;
    char[260] base;
    splitPath(&buf[0], dst, &base[0]);
}

// ---------- resource scanning ----------
fn bool isResExt(char* s)
{
    return endsWithI(s, ".ico") || endsWithI(s, ".png") || endsWithI(s, ".jpg") ||
           endsWithI(s, ".jpeg") || endsWithI(s, ".bmp") || endsWithI(s, ".gif");
}
fn void addResource(char* path, bool isIcon, bool isExeIcon)
{
    for (int i = 0; i < resCount; i++) {
        if (scmp(&resPaths[i][0], path) == 0) {
            if (isExeIcon) resIds[i] = 1;
            return;
        }
    }
    if (resCount >= MAX_RES) return;
    scpy(&resPaths[resCount][0], path);
    resIsIcon[resCount] = isIcon;
    if (isExeIcon) { resIds[resCount] = 1; }
    else { resIds[resCount] = nextId; nextId++; }
    resCount++;
}
// find funcName( ... "file.ext" ... ) ; pick string literal with resource extension
fn void scanFor(char* text, char* funcName, bool isIcon, bool isExeIcon)
{
    int flen = (int)slen(funcName);
    char* p = text;
    while (true) {
        p = sstr(p, funcName);
        if (!p) return;
        char* q = p + flen;
        // skip spaces, expect (
        while (*q == ' ' || *q == '\t') q++;
        if (*q != '(') { p = q; continue; }
        // scan until ; collecting string literals
        char* r = q;
        while (*r && *r != ';') {
            if (*r == '"') {
                char[260] lit;
                int j = 0;
                r++;
                while (*r && *r != '"' && j < 259) {
                    if (*r == '\\' && r[1] == '\\') r++; // unescape \\
                    lit[j] = *r; j++; r++;
                }
                lit[j] = 0;
                if (isResExt(&lit[0])) addResource(&lit[0], isIcon, isExeIcon);
            }
            if (*r) r++;
        }
        p = q + 1;
    }
}
fn void scanFile(char* path)
{
    int len;
    char* text = readWholeFile(path, &len);
    if (!text) return;
    scanFor(text, "setExeIcon", true, true);
    scanFor(text, "newTrayIcon", true, false);
    scanFor(text, "updateIcon", true, false);
    scanFor(text, "showBalloon", true, false);
    scanFor(text, "addTrayIcon", true, false);
    scanFor(text, "newPictureBox", false, false);
    scanFor(text, "setImage", false, false);
    scanFor(text, "newImage", false, false);
    libc::free(text);
}
// run dir command, read output lines, call scanFile / collect into list file
fn int runDirToFile(char* cmd, char* listPath)
{
    char[2048] full;
    libc::sprintf(&full[0], "%s > \"%s\" 2>nul", cmd, listPath);
    return libc::system((ZString)(&full[0]));
}

// Patch PE subsystem console(3) -> windows(2) for release, no @winmain needed
fn void patchSubsystemWindows(char* exePath)
{
    void* f = libc::fopen((ZString)exePath, "r+b");
    if (!f) { libc::printf("Cannot patch subsystem: %s\n", exePath); return; }
    libc::fseek(f, 0x3C, 0);
    int peOff = 0;
    libc::fread(&peOff, 1, 4, f);
    // subsystem field: PE sig(4) + COFF header(20) + optional header offset 68
    long subOff = (long)peOff + 4 + 20 + 68;
    libc::fseek(f, subOff, 0);
    short sub = 0;
    libc::fread(&sub, 1, 2, f);
    if (sub == 3) {
        short win = 2;
        libc::fseek(f, subOff, 0);
        libc::fwrite(&win, 1, 2, f);
        libc::printf("Subsystem patched to windows\n");
    }
    libc::fclose(f);
}

fn int main(String[] args)
{
    if (args.len < 2) {
        libc::printf("Usage: cforms app.c3 [-run | -build] [-of=app2.exe] [-df=\"extra flags\"]\n");
        return 1;
    }
    char[1024] srcPath;
    copyStr(&srcPath[0], args[1]);
    bool doRun = false;
    bool release = false;
    char[1024] outName; outName[0] = 0;
    char[1024] extraFlags; extraFlags[0] = 0;
    for (int i = 2; i < args.len; i++) {
        char[1024] a;
        copyStr(&a[0], args[i]);
        if (scmp(&a[0], (char*)"-run") == 0) { doRun = true; }
        else if (scmp(&a[0], (char*)"-build") == 0) { release = true; }
        else if (startsWith(&a[0], (char*)"-of=")) { scpy(&outName[0], &a[4]); }
        else if (startsWith(&a[0], (char*)"--out=")) { scpy(&outName[0], &a[6]); }
        else if (startsWith(&a[0], (char*)"-df=")) { scpy(&extraFlags[0], &a[4]); }
        else if (scmp(&a[0], (char*)".exe") == 0 && outName[0]) { scat(&outName[0], (char*)".exe"); }
        else { libc::printf("Unknown option: %s\n", &a[0]); }
    }
    // Allow extensionless source: cforms main -build
    if (!endsWithI(&srcPath[0], ".c3")) {
        char[1024] dotted;
        scpy(&dotted[0], &srcPath[0]);
        scat(&dotted[0], (char*)".c3");
        bool exactExists = fileExists(&srcPath[0]);
        bool dottedExists = fileExists(&dotted[0]);
        if (exactExists && dottedExists) {
            libc::printf("ERROR: ambiguous source: both %s and %s exist\n", &srcPath[0], &dotted[0]);
            libc::printf("       Give the full file name to choose one.\n");
            return 1;
        }
        if (!exactExists && dottedExists) {
            scpy(&srcPath[0], &dotted[0]);
        } else if (!exactExists && !dottedExists) {
            libc::printf("ERROR: source file not found: %s (also tried %s)\n", &srcPath[0], &dotted[0]);
            return 1;
        }
    } else if (!fileExists(&srcPath[0])) {
        libc::printf("ERROR: source file not found: %s\n", &srcPath[0]);
        return 1;
    }
    libc::printf("Source: %s\n", &srcPath[0]);
    splitPath(&srcPath[0], &srcDir[0], &srcBase[0]);

    // copy vs shared mode
    char[1200] test;
    libc::sprintf(&test[0], "%ssrc\\commons.c3", &srcDir[0]);
    if (fileExists(&test[0])) {
        copyMode = true;
        scpy(&libDir[0], &srcDir[0]);
    } else {
        copyMode = false;
        getExeDir(&libDir[0]);
        libc::sprintf(&test[0], "%ssrc\\commons.c3", &libDir[0]);
        if (!fileExists(&test[0])) {
            libc::printf("Cannot find cforms lib: no src\\commons.c3 next to %s or cforms.exe\n", &srcPath[0]);
            return 1;
        }
    }
    libc::printf(copyMode ? "Copy mode\n" : "Shared mode\n");

    // project mode?
    libc::sprintf(&test[0], "%sproject.json", &srcDir[0]);
    projectMode = fileExists(&test[0]);
    if (projectMode) libc::printf("Project mode (project.json)\n");

    // scan for resources
    char[1200] listPath;
    libc::sprintf(&listPath[0], "%s%s_scanlist.txt", &srcDir[0], &srcBase[0]);
    if (projectMode) {
        char[2048] cmd;
        if (srcDir[0]) { libc::sprintf(&cmd[0], "dir /s /b \"%s*.c3\"", &srcDir[0]); }
        else { libc::sprintf(&cmd[0], "dir /s /b \"*.c3\""); }
        runDirToFile(&cmd[0], &listPath[0]);
        int len;
        char* list = readWholeFile(&listPath[0], &len);
        if (list) {
            char* line = (char*)libc::strtok((ZString)list, "\r\n");
            while (line) {
                // skip lib src folder and generated ids file
                if (!sstr(line, (char*)"\\src\\") && !sstr(line, (char*)"_resource_ids.c3")) { scanFile(line); }
                line = (char*)libc::strtok(null, "\r\n");
            }
            libc::free(list);
        }
        libc::remove((ZString)(&listPath[0]));
    } else {
        scanFile(&srcPath[0]);
    }

    // verify resource files exist
    bool missing = false;
    for (int i = 0; i < resCount; i++) {
        if (resPaths[i][1] == ':') { scpy(&test[0], &resPaths[i][0]); }
        else { libc::sprintf(&test[0], "%s%s", &srcDir[0], &resPaths[i][0]); }
        if (!fileExists(&test[0])) {
            libc::printf("Missing resource file: %s\n", &test[0]);
            missing = true;
        }
    }
    if (missing) return 1;
    libc::printf("Resources: %d\n", resCount);

    // manifest
    char[1200] manifestPath;
    libc::sprintf(&manifestPath[0], "%s%s.manifest", &srcDir[0], &srcBase[0]);
    char[2048] manifest;
    libc::sprintf(&manifest[0],
        "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n"
        "<assembly xmlns=\"urn:schemas-microsoft-com:asm.v1\" manifestVersion=\"1.0\">\n"
        "<assemblyIdentity version=\"1.0.0.0\" name=\"%s\"/>\n"
        "<dependency><dependentAssembly>"
        "<assemblyIdentity type=\"win32\" name=\"Microsoft.Windows.Common-Controls\" "
        "version=\"6.0.0.0\" processorArchitecture=\"*\" publicKeyToken=\"6595b64144ccf1df\" language=\"*\"/>"
        "</dependentAssembly></dependency>\n"
        "<trustInfo xmlns=\"urn:schemas-microsoft-com:asm.v3\"><security><requestedPrivileges>"
        "<requestedExecutionLevel level=\"asInvoker\" uiAccess=\"false\"/>"
        "</requestedPrivileges></security></trustInfo>\n"
        "</assembly>\n", &srcBase[0]);
    writeWholeFile(&manifestPath[0], &manifest[0]);

    // .rc file, paths relative to rc location (= srcDir)
    char[1200] rcPath;
    char[1200] resPath;
    libc::sprintf(&rcPath[0], "%s%s.rc", &srcDir[0], &srcBase[0]);
    libc::sprintf(&resPath[0], "%s%s.res", &srcDir[0], &srcBase[0]);
    char* rcText = (char*)libc::malloc(65536);
    libc::sprintf(rcText, "1 24 \"%s.manifest\"\n", &srcBase[0]);
    for (int i = 0; i < resCount; i++) {
        char[600] line;
        // rc needs doubled backslashes
        char[520] esc;
        int j = 0;
        for (int k = 0; resPaths[i][k]; k++) {
            if (resPaths[i][k] == '\\') { esc[j] = '\\'; j++; }
            esc[j] = resPaths[i][k]; j++;
        }
        esc[j] = 0;
        libc::sprintf(&line[0], "%d %s \"%s\"\n", resIds[i],
                      resIsIcon[i] ? "ICON" : "RCDATA", &esc[0]);
        scat(rcText, &line[0]);
    }
    writeWholeFile(&rcPath[0], rcText);

    // find rc.exe
    char[1200] rcExe;
    rcExe[0] = 0;
    {
        char[2048] cmd;
        libc::sprintf(&cmd[0], "dir /s /b \"C:\\Program Files (x86)\\Windows Kits\\10\\bin\\rc.exe\"");
        runDirToFile(&cmd[0], &listPath[0]);
        int len;
        char* list = readWholeFile(&listPath[0], &len);
        if (list) {
            char* line = (char*)libc::strtok((ZString)list, "\r\n");
            while (line) {
                if (sstr(line, (char*)"\\x64\\rc.exe")) scpy(&rcExe[0], line);
                line = (char*)libc::strtok(null, "\r\n");
            }
            libc::free(list);
        }
        libc::remove((ZString)(&listPath[0]));
    }
    if (!rcExe[0]) { libc::printf("rc.exe not found in Windows Kits\n"); return 1; }

    char[4096] cmd;
    libc::sprintf(&cmd[0], "\"\"%s\" /nologo /fo \"%s\" \"%s\"\"", &rcExe[0], &resPath[0], &rcPath[0]);
    libc::printf("%s\n", &cmd[0]);
    if (libc::system((ZString)(&cmd[0])) != 0) { libc::printf("rc.exe failed\n"); return 1; }

    // generated ids file
    char[1200] idsPath;
    libc::sprintf(&idsPath[0], "%s%s_resource_ids.c3", &srcDir[0], &srcBase[0]);
    char* idsText = (char*)libc::malloc(65536);
    libc::sprintf(idsText,
        "// Generated by cforms builder, do not edit\nmodule cforms;\n"
        "fn void register_%s_resources() @init\n{\n", &srcBase[0]);
    for (int i = 0; i < resCount; i++) {
        char[600] line;
        char[520] esc;
        int j = 0;
        for (int k = 0; resPaths[i][k]; k++) {
            if (resPaths[i][k] == '\\') { esc[j] = '\\'; j++; }
            esc[j] = resPaths[i][k]; j++;
        }
        esc[j] = 0;
        libc::sprintf(&line[0], "\taddResourceId(\"%s\", %d);\n", &esc[0], resIds[i]);
        scat(idsText, &line[0]);
    }
    scat(idsText, (char*)"}\n");
    writeWholeFile(&idsPath[0], idsText);

    // output exe name
    char[1200] exePath;
    if (outName[0]) {
        if (schr(&outName[0], '\\')) { scpy(&exePath[0], &outName[0]); }
        else { libc::sprintf(&exePath[0], "%s%s", &srcDir[0], &outName[0]); }
    } else {
        libc::sprintf(&exePath[0], "%s%s.exe", &srcDir[0], &srcBase[0]);
    }
    char[260] exeBase;
    char[1024] exeDir;
    splitPath(&exePath[0], &exeDir[0], &exeBase[0]);

    char* big = (char*)libc::malloc(65536);
    if (projectMode) {
        libc::sprintf(big, "c3c build --sources \"%s\" -z \"%s\" %s %s",
            &idsPath[0], &resPath[0],
            release ? "-O2" : "-O0",
            &extraFlags[0]);
        // run from project folder
        char[65536] dummy; // placeholder to keep compiler honest about big usage below
        dummy[0] = 0;
        char* full = (char*)libc::malloc(65536);
        if (srcDir[0]) {
            char[1024] cdDir;
            scpy(&cdDir[0], &srcDir[0]);
            int l = (int)slen(&cdDir[0]);
            if (l > 0 && cdDir[l - 1] == '\\') cdDir[l - 1] = 0;
            libc::sprintf(full, "cd /d \"%s\" && %s", &cdDir[0], big);
        } else { scpy(full, big); }
        libc::printf("%s\n", full);
        if (libc::system((ZString)full) != 0) { libc::printf("c3c build failed\n"); return 1; }

        // find target name in project.json: first quoted string after "targets"
        char[1200] projPath;
        libc::sprintf(&projPath[0], "%sproject.json", &srcDir[0]);
        int len;
        char* proj = readWholeFile(&projPath[0], &len);
        char[260] target;
        scpy(&target[0], &srcBase[0]);
        if (proj) {
            char* t = sstr(proj, (char*)"\"targets\"");
            if (t) {
                t = schr(t + 9, '"');
                if (t) {
                    t++;
                    int j = 0;
                    while (*t && *t != '"' && j < 259) { target[j] = *t; j++; t++; }
                    target[j] = 0;
                }
            }
            libc::free(proj);
        }
        char[1200] builtExe;
        libc::sprintf(&builtExe[0], "%sout\\%s.exe", &srcDir[0], &target[0]);
        if (outName[0]) {
            libc::sprintf(&cmd[0], "copy /y \"%s\" \"%s\" >nul", &builtExe[0], &exePath[0]);
            libc::system((ZString)(&cmd[0]));
        } else {
            scpy(&exePath[0], &builtExe[0]);
        }
    } else {
        // compile mode: enumerate lib src files
        char[2048] dcmd;
        libc::sprintf(&dcmd[0], "dir /b \"%ssrc\\*.c3\"", &libDir[0]);
        runDirToFile(&dcmd[0], &listPath[0]);
        int len;
        char* list = readWholeFile(&listPath[0], &len);
        libc::sprintf(big, "c3c compile -o \"%s\" \"%s\"", &exeBase[0], &srcPath[0]);
        if (list) {
            char* line = (char*)libc::strtok((ZString)list, "\r\n");
            while (line) {
                char[1400] piece;
                libc::sprintf(&piece[0], " \"%ssrc\\%s\"", &libDir[0], line);
                scat(big, &piece[0]);
                line = (char*)libc::strtok(null, "\r\n");
            }
            libc::free(list);
        }
        libc::remove((ZString)(&listPath[0]));
        char[4096] tail;
        libc::sprintf(&tail[0],
            " \"%s\" -z \"%s\""
            " -l user32.lib -l kernel32.lib -l gdi32.lib -l Comctl32.lib -l Comdlg32"
            " -l Shell32 -l Ole32 -l Shcore.lib -l UxTheme.lib -l Gdiplus.lib %s %s",
            &idsPath[0], &resPath[0],
            release ? "-O2" : "-O0",
            &extraFlags[0]);
        scat(big, &tail[0]);
        // run from exe folder so -o name lands there
        char* full = (char*)libc::malloc(65536);
        if (exeDir[0]) {
            char[1024] cdDir;
            scpy(&cdDir[0], &exeDir[0]);
            int l = (int)slen(&cdDir[0]);
            if (l > 0 && cdDir[l - 1] == '\\') cdDir[l - 1] = 0;
            libc::sprintf(full, "cd /d \"%s\" && %s", &cdDir[0], big);
        } else { scpy(full, big); }
        libc::printf("%s\n", full);
        if (libc::system((ZString)full) != 0) { libc::printf("c3c compile failed\n"); return 1; }
    }
    if (release) { patchSubsystemWindows(&exePath[0]); }
    libc::printf("Built %s\n", &exePath[0]);

    if (doRun) {
        libc::sprintf(&cmd[0], "\"\"%s\"\"", &exePath[0]);
        libc::system((ZString)(&cmd[0]));
    }
    return 0;
}
