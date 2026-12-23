/* Single-file Windows version: the game with its libraries is stored in the
   resources of this program (see itch.sh). They are unpacked in a new temporary
   folder, which is deleted when the game ends. Only the Windows API is used, no
   C library, so that it has nothing else to depend on. */
#include <windows.h>

#define MAX_FILES 32

static WCHAR dir[MAX_PATH+16], path[MAX_PATH+128], command[MAX_PATH+130];
static WCHAR names[MAX_FILES][64];
static int count = 0, failed = 0;

static void full_path(const WCHAR *name)
{
  lstrcpyW(path, dir);
  lstrcatW(path, L"\\");
  lstrcatW(path, name);
}

/* the name of the resource is the name of the file */
static BOOL CALLBACK unpack(HMODULE m, LPCWSTR type, LPWSTR name, LONG_PTR p)
{
  HRSRC r = FindResourceW(m, name, type);
  HGLOBAL g = r ? LoadResource(m, r) : NULL;
  DWORD size = r ? SizeofResource(m, r) : 0, done = 0;
  HANDLE f;
  (void)p;
  if (!g || count == MAX_FILES || lstrlenW(name) > 63) {
    failed = 1;
    return FALSE;
  }
  full_path(name);
  f = CreateFileW(path, GENERIC_WRITE, 0, NULL, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, NULL);
  if (f == INVALID_HANDLE_VALUE) {
    failed = 1;
    return FALSE;
  }
  lstrcpyW(names[count++], name);
  if (!WriteFile(f, LockResource(g), size, &done, NULL) || done != size)
    failed = 1;
  CloseHandle(f);
  return !failed;
}

static void clean(void)
{
  int i, try;
  for (i = 0; i < count; i++) {
    full_path(names[i]);
    /* the system may hold a file for a moment after the end of the game */
    for (try = 0; try < 20 && !DeleteFileW(path) && GetLastError() != ERROR_FILE_NOT_FOUND; try++)
      Sleep(100);
  }
  RemoveDirectoryW(dir);
}

void start(void)
{
  static STARTUPINFOW si;
  static PROCESS_INFORMATION pi;
  WCHAR temp[MAX_PATH+1], id[64];
  DWORD code = 1, n = GetTempPathW(MAX_PATH, temp);
  int i, made = 0;
  if (n > 0 && n < MAX_PATH-60) {
    for (i = 0; i < 100 && !made; i++) {
      wsprintfW(id, L"orbital-ballistics-%lu-%lu", GetCurrentProcessId(), GetTickCount()+i);
      lstrcpyW(dir, temp);
      lstrcatW(dir, id);
      made = CreateDirectoryW(dir, NULL);
    }
  }
  if (made) {
    EnumResourceNamesW(NULL, (LPCWSTR)RT_RCDATA, unpack, 0);
    if (!failed && count > 0) {
      full_path(L"ORBITALBALLISTICS.EXE");
      wsprintfW(command, L"\"%s\"", path);
      si.cb = sizeof(si);
      if (CreateProcessW(path, command, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi)) {
        WaitForSingleObject(pi.hProcess, INFINITE);
        GetExitCodeProcess(pi.hProcess, &code);
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
      } else
        failed = 1;
    }
    clean();
  }
  if (!made || failed || count == 0)
    MessageBoxW(NULL, L"The game could not be unpacked in the temporary folder. Is the disk full?", L"Orbital Ballistics", MB_ICONERROR);
  ExitProcess(code);
}
