/* The display service sets this property on lid and HDMI transitions. */
static void
setbarfont(void)
{
	Atom type;
	int format;
	unsigned long count, remaining;
	unsigned char *value = NULL;
	const char *tvfonts[] = { "monospace:pixelsize=44.44" };
	Fnt *old = drw->fonts;
	Monitor *m;
	int tv = 0;

	if (XGetWindowProperty(dpy, root, XInternAtom(dpy, "_VICTUS_TV", False),
	    0, 1, False, XA_STRING, &type, &format, &count, &remaining, &value) == Success
	    && format == 8 && count && value[0] == '1')
		tv = 1;
	if (value)
		XFree(value);
	if (!drw_fontset_create(drw, tv ? tvfonts : fonts, tv ? LENGTH(tvfonts) : LENGTH(fonts)))
		die("no fonts could be loaded.");
	lrpad = drw->fonts->h;
	bh = tv ? 55 : drw->fonts->h + 2;
	if (!old)
		return;
	drw_fontset_free(old);
	drw_resize(drw, sw, bh);
	for (m = mons; m; m = m->next) {
		updatebarpos(m);
		XMoveResizeWindow(dpy, m->barwin, m->wx, m->by, m->ww, bh);
	}
	arrange(NULL);
	drawbars();
}
