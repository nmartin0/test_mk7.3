# drive.py OUTDIR MKBUILD DISK SCRIPT -- boot headless (docs/tools/boot.sh, run from $REPO or the current directory); SCRIPT lines: "sleep N", "shot NAME", "type TEXT", "key K", "mon CMD", "every N COUNT PREFIX".  Screenshots are saved as PNG.  Needs PIL.
import subprocess, sys, time, os
out, B, disk, script = sys.argv[1:5]
env = dict(os.environ, MK_BUILD=B, HEADLESS="1")
p = subprocess.Popen(["sh", "docs/tools/boot.sh", disk] + os.environ.get("QARGS","").split(), cwd=os.environ.get("REPO", os.getcwd()), env=env,
                     stdin=subprocess.PIPE, stdout=open(out+"/drive.out","w"), stderr=subprocess.STDOUT, text=True)
def mon(c):
    p.stdin.write(c+"\n"); p.stdin.flush(); time.sleep(0.15)
keymap = {' ':'spc','\n':'ret','-':'minus','/':'slash','.':'dot',';':'semicolon','=':'equal',
          '|':'shift-backslash','>':'shift-dot','<':'shift-comma','*':'shift-8','_':'shift-minus',
          '"':'shift-apostrophe',"'":'apostrophe',',':'comma','&':'shift-7','$':'shift-4',':':'shift-semicolon','~':'shift-grave_accent','\\':'backslash','+':'shift-equal','(':'shift-9',')':'shift-0','!':'shift-1','@':'shift-2','#':'shift-3','%':'shift-5','^':'shift-6','?':'shift-slash','[':'bracket_left',']':'bracket_right','{':'shift-bracket_left','}':'shift-bracket_right','`':'grave_accent'}
for line in open(script):
    line = line.rstrip("\n")
    if not line: continue
    cmd, _, arg = line.partition(" ")
    if cmd == "sleep": time.sleep(float(arg))
    elif cmd == "shot": mon("screendump %s/%s.ppm" % (out, arg))
    elif cmd == "key": mon("sendkey "+arg)
    elif cmd == "mon": mon(arg); time.sleep(5)
    elif cmd == "type":
        for ch in arg.replace("\\n","\n"):
            k = keymap.get(ch) or (("shift-"+ch.lower()) if ch.isupper() else ch)
            mon("sendkey "+k)
    elif cmd == "every":   # every N COUNT prefix
        n, c, pre = arg.split()
        for i in range(int(c)):
            time.sleep(float(n)); mon("screendump %s/%s%03d.ppm" % (out, pre, i))
mon("quit"); p.wait(timeout=30)
from PIL import Image
for f in sorted(os.listdir(out)):
    if f.endswith(".ppm"):
        Image.open(out+"/"+f).save(out+"/"+f[:-4]+".png"); os.remove(out+"/"+f)
