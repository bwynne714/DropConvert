"""Build both downloads with Python 3, LLVM and GNU binutils on x86-64 Linux."""
import base64
import gzip
import plistlib
import subprocess
import shutil
import tempfile
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / 'dist'
DIST.mkdir(exist_ok=True)

def run(*args):
    subprocess.run(args, check=True)

def windows(tmp):
    source = (ROOT / 'windows/app.ps1').read_text(encoding='utf-8')
    compressed = base64.b64encode(gzip.compress(source.encode('utf-8'), mtime=0)).decode()
    bootstrap = (
        f"$data=[Convert]::FromBase64String('{compressed}');"
        "$buffer=[IO.MemoryStream]::new($data);"
        "$gzip=[IO.Compression.GZipStream]::new($buffer,[IO.Compression.CompressionMode]::Decompress);"
        "$reader=[IO.StreamReader]::new($gzip);"
        "try { & ([ScriptBlock]::Create($reader.ReadToEnd())) } finally { $reader.Dispose() }"
    )
    encoded = base64.b64encode(bootstrap.encode('utf-16le')).decode()
    cmd = 'powershell.exe -NoLogo -NoProfile -STA -EncodedCommand ' + encoded
    if len(cmd) >= 32767:
        raise ValueError('Script exceeds Windows command line limit')
    assembly = (ROOT / 'windows/launcher.s').read_text() + '\n.data\n'
    for label, value in [('command',cmd),('suffix',r'\WindowsPowerShell\v1.0\powershell.exe'),
                         ('title','DropConvert'),('error_message','Windows PowerShell could not start DropConvert.')]:
        assembly += label + ':\n'
        utf16 = (value + '\0').encode('utf-16le')
        for i in range(0,len(utf16),128):
            assembly += '.byte ' + ','.join(map(str,utf16[i:i+128])) + '\n'
    launcher = tmp/'launcher.s'
    launcher.write_text(assembly)
    compiler = shutil.which('clang')
    if compiler:
        run(compiler,'--target=x86_64-w64-windows-gnu','-c',launcher,'-o',tmp/'launcher.obj')
    else:
        run('llvm-mc','-triple=x86_64-pc-windows-msvc','-filetype=obj',launcher,'-o',tmp/'launcher.obj')
    # Build import libraries only. The actual functions come from the Windows system DLLs.
    libs = []
    for dll, names in {'KERNEL32':['GetSystemDirectoryW','CreateProcessW','lstrcatW','ExitProcess'],
                       'USER32':['MessageBoxW']}.items():
        asm = tmp / (dll + '.s')
        asm.write_text('\n'.join(f'.globl {name}\n{name}: ret' for name in names) + '\n')
        obj = tmp / (dll + '.obj')
        run('as','--64',asm,'-o',tmp/'stub.o')
        run('objcopy','-O','pe-x86-64',tmp/'stub.o',obj)
        definition = tmp / (dll + '.def')
        definition.write_text(f'LIBRARY {dll}.dll\nEXPORTS\n' + '\n'.join(names))
        lib = tmp / (dll + '.a')
        run('ld','-mi386pep','--dll','--no-insert-timestamp','-e',names[0],definition,obj,
            '--out-implib',lib,'-o',tmp/(dll+'.dll'))
        libs.append(lib)
    run('ld','-mi386pep','--subsystem','windows','--no-insert-timestamp','--nxcompat',
        '-e','start','-s',tmp/'launcher.obj',*libs,'-o',DIST/'DropConvert.exe')

def mac():
    info = {'CFBundleName':'DropConvert','CFBundleDisplayName':'DropConvert',
            'CFBundleIdentifier':'local.dropconvert.desktop','CFBundleExecutable':'DropConvert',
            'CFBundlePackageType':'APPL','CFBundleVersion':'4','CFBundleShortVersionString':'1.3',
            'LSMinimumSystemVersion':'11.0','NSHighResolutionCapable':True}
    launcher = b'#!/bin/sh\nexec /usr/bin/osascript -l JavaScript "$(dirname "$0")/../Resources/app.js"\n'
    with ZipFile(DIST/'DropConvert-mac.zip','w') as archive:
        for name, data, mode in [('Info.plist',plistlib.dumps(info),0o644),
                                 ('MacOS/DropConvert',launcher,0o755),
                                 ('Resources/app.js',(ROOT/'mac/app.js').read_bytes(),0o644)]:
            entry = ZipInfo('DropConvert.app/Contents/'+name)
            entry.create_system = 3
            entry.external_attr = (0o100000 | mode) << 16
            archive.writestr(entry,data,compress_type=ZIP_DEFLATED)

if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as directory:
        windows(Path(directory))
    mac()
