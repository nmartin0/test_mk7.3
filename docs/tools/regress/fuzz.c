/* fuzz.c -- hostile mmap/munmap/mprotect arguments, in a child; the parent checks it lives to exit(0) */
extern int sc(int code, ...);
extern int scerr;
extern long long sc2(int code, ...);
static int con = -1, ser = -1;
static int len(const char *s){int n=0;while(s[n])n++;return n;}
static void out(const char *s){ sc(4, con, s, len(s)); if (ser >= 0) sc(4, ser, s, len(s)); }
static void num(long v){ char b[24]; int i=23; int neg=v<0; unsigned long u=neg?-v:v; b[i]=0; do{b[--i]='0'+u%10;u/=10;}while(u); if(neg)b[--i]='-'; out(b+i);}
static unsigned int rs = 2463534242u;
static unsigned int rnd(void){ rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
static unsigned int pick(void)
{
	static const unsigned int v[] = { 0, 1, 0xfff, 0x1000, 0x1001, 0x2000, 0x7fffffff, 0x80000000u, 0xffffffffu, 0xfffff000u, 0xfffff001u,
		0x4000000, 0x3fff000, 0xbffff000u, 0xc0000000u, 0x7fffe000, 0x10000, 0x8000, 0x1fffffff };
	unsigned int r = rnd();
	return (r & 3) == 0 ? rnd() : (r & 3) == 1 ? (rnd() & 0xfffff000u) : v[rnd() % (sizeof v / sizeof v[0])];
}
static void child(int n)
{
	int i, fds[6], nf = 0; unsigned long a;
	long hist[8] = {0};
	fds[nf++] = sc(5, "/sbin/init", 0, 0);
	fds[nf++] = sc(5, "/etc/passwd", 0, 0);
	fds[nf++] = sc(5, "/", 0, 0);
	fds[nf++] = sc(5, "/dev/null", 2, 0);
	{ long long pp = sc2(42); fds[nf++] = (int)pp; }
	for (i = 0; i < n; i++) {
		unsigned int addr = pick(), l = pick(), pr = rnd() & 15, fl = rnd() & 0x13ff, off = pick(), hi = (rnd() & 7) == 0 ? rnd() : 0;
		if (fl & 0x10) {	/* MAP_FIXED: off the program and its stack, except the wrap case */
			unsigned int k = rnd() & 15;
			if (k == 1) addr = 0xfffff000u;
			else addr = 0x10000000 + (addr & 0x0ffff000) + (k == 0 ? 1 : 0);
			if (l < 0x80000000u) l &= 0x07ffffff;
		}
		int fd = (rnd() & 3) == 0 ? (int)(rnd() % 40) - 3 : fds[rnd() % nf];
		if ((fl & 0x1000) && (rnd() & 1)) fd = -1;
		a = sc(197, addr, l, pr, fl, fd, 0, off, hi);
		hist[scerr ? (a == 22 ? 1 : a == 12 ? 2 : a == 13 ? 3 : a == 9 ? 4 : a == 19 ? 6 : 5) : 0]++;
		if (!scerr) {
			if (rnd() & 1) sc(73, a & ~0xfffu, l & 0x0fffffff);
			else if (rnd() & 1) sc(74, a & ~0xfffu, l & 0x0fffffff, rnd() & 7);
		}
		if (i % 2000 == 0) { out(" fuzz "); num(i); out("\n"); }
	}
	out("FUZZ ok "); num(hist[0]); out(" EINVAL "); num(hist[1]); out(" ENOMEM "); num(hist[2]); out(" EACCES "); num(hist[3]);
	out(" EBADF "); num(hist[4]); out(" ENODEV "); num(hist[6]); out(" other "); num(hist[5]); out("\n");
	sc(1, 0);
}
int start_c(int *kframe)
{
	long long fr; int st = -1;
	(void)kframe;
	con = sc(5, "/dev/console", 2, 0);
	ser = sc(5, "/dev/tty00", 1 | 4, 0);
	if (scerr) ser = -1; else sc(92, ser, 4, 0);
	out("\n== fuzz ==\n");
	fr = sc2(2);
	if (!scerr && (int)(fr >> 32) == 1) child(5000);
	sc(7, (int)fr, &st, 0, 0);
	out("FUZZ child status "); num(st); out("\n");
	out("done\n");
	sc(1, 0);
	return 0;
}
