/* sockfuzz.c -- hostile bind, connect, sendto, recvfrom, setsockopt, getsockopt and utimes arguments, in a child; the parent checks it lives to exit(0) and that sockets still carry data */
extern int sc(int code, ...);
extern int scerr;
extern long long sc2(int code, ...);
static int con = -1, ser = -1;
static int len(const char *s){int n=0;while(s[n])n++;return n;}
static void out(const char *s){ sc(4, con, s, len(s)); if (ser >= 0) sc(4, ser, s, len(s)); }
static void num(long v){ char b[24]; int i=23; int neg=v<0; unsigned long u=neg?-v:v; b[i]=0; do{b[--i]='0'+u%10;u/=10;}while(u); if(neg)b[--i]='-'; out(b+i);}
static unsigned int rs = 2463534242u;
static unsigned int rnd(void){ rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
static char buf[4096], buf2[4096];
static unsigned int pick(void)
{
	static const unsigned int v[] = { 0, 1, 2, 3, 4, 8, 16, 100, 104, 106, 107, 108, 109, 112, 127, 128, 129, 1024, 4096, 4097, 65536, 70000,
		0x7fffffff, 0x80000000u, 0xffffffffu, 0xfffffffeu, 0x40000000, 0x10000, 0xfff, 0x1000 };
	unsigned int r = rnd();
	return (r & 3) == 0 ? rnd() : v[rnd() % (sizeof v / sizeof v[0])];
}
static void *ptr(void)	/* a good buffer, another, or a bad address of one kind or another */
{
	static const unsigned long bad[] = { 0, 0x10, 0x1000, 0xfffff000ul, 0xc0000000ul, 0xbffffff0ul, 0xffffffffUL };
	unsigned int r = rnd() % 8;
	return r < 3 ? (void *)buf : r < 5 ? (void *)buf2 : (void *)bad[rnd() % 7];
}
struct sun { unsigned char len, fam; char path[104]; };
static void child(int n)
{
	int i, fds[12], nf = 0, sv[2], k; unsigned long a; long hist[8] = {0};
	struct sun ua; long long pp;
	fds[nf++] = sc(5, "/etc/passwd", 0, 0);
	fds[nf++] = 0;
	sc(135, 1, 2, 0, sv); fds[nf++] = sv[0]; fds[nf++] = sv[1];
	sc(135, 1, 1, 0, sv); fds[nf++] = sv[0]; fds[nf++] = sv[1];
	fds[nf++] = sc(97, 1, 2, 0); fds[nf++] = sc(97, 1, 1, 0); fds[nf++] = sc(97, 2, 2, 0);
	/* Lite2 sosend() sleeps on a full socket unless the socket itself is non-blocking (MSG_DONTWAIT is honoured only by soreceive), so make them so */
	for (i = 2; i < nf; i++) if (fds[i] >= 0) sc(92, fds[i], 4, 4);
	for (i = 0; i < (int)sizeof buf; i++) buf[i] = 'a' + i % 26;
	for (i = 0; i < n; i++) {
		unsigned int w = rnd() % 8, r = rnd(); int fd = (r & 7) == 0 ? (int)(rnd() % 40) - 3 : fds[rnd() % nf];
		unsigned int fl = (rnd() & 1) ? 0x80 : ((rnd() & 0xffff) | 0x80) & ~0x40u;	/* MSG_DONTWAIT always; never MSG_WAITALL: soreceive() (Lite2's too) sleeps for more data after a partial read even so, which is a program blocking itself, not a fault */
		if (rnd() & 1) { ua.fam = (rnd() & 3) ? 1 : (unsigned char)rnd(); ua.len = (unsigned char)pick(); for (k = 0; k < 20; k++) ua.path[k] = "/tmp/xyz"[k % 8]; ua.path[20] = 0; }
		switch (w) {
		case 0: a = sc(104, fd, (rnd() & 1) ? (void *)&ua : ptr(), pick()); break;
		case 1: a = sc(98, fd, (rnd() & 1) ? (void *)&ua : ptr(), pick()); break;
		case 2: a = sc(133, fd, ptr(), pick() & ((rnd() & 1) ? 0xfff : 0xffffffffu), fl, (rnd() & 1) ? (void *)&ua : ptr(), pick()); break;
		case 3: a = sc(29, fd, ptr(), pick() & ((rnd() & 1) ? 0xfff : 0xffffffffu), fl, ptr(), ptr()); break;
		case 4: a = sc(105, fd, (rnd() & 1) ? 0xffff : rnd() & 0xffff, rnd() & 0xffff, ptr(), pick()); break;
		case 5: a = sc(118, fd, (rnd() & 1) ? 0xffff : rnd() & 0xffff, rnd() & 0xffff, ptr(), ptr()); break;
		case 6: a = sc(138, ptr(), ptr()); break;
		default: { int len = (int)(pick() & 0xfff); a = sc((rnd() & 1) ? 133 : 29, fd, buf, len, 0x80, 0, 0); } break;
		}
		hist[scerr ? (a == 22 ? 1 : a == 14 ? 2 : a == 9 ? 3 : a == 38 ? 4 : 5) : 0]++;
		if (i % 2000 == 0) { out(" sockfuzz "); num(i); out("\n"); }
	}
	/* the sockets still carry data, and the file table is intact */
	sc(135, 1, 2, 0, sv);
	a = sc(133, sv[0], "ping", 4, 0, 0, 0); i = scerr;
	pp = sc(29, sv[1], buf2, 16, 0, 0, 0);
	out("FUZZ ok "); num(hist[0]); out(" EINVAL "); num(hist[1]); out(" EFAULT "); num(hist[2]); out(" EBADF "); num(hist[3]);
	out(" ENOTSOCK "); num(hist[4]); out(" other "); num(hist[5]); out("\n");
	out("FUZZ after: sendto "); num(i ? -1 : (long)a); out(" recvfrom "); num((long)pp); out(" "); out(buf2[0] == 'p' ? "data ok" : "DATA BAD"); out("\n");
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
