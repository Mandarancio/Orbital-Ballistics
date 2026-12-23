# Installs the game for the love command (LÖVE 11.5). There is nothing to build.
PREFIX ?= /usr/local
ID = io.github.mandarancio.Orbital_Ballistics
DATA = $(PREFIX)/share/orbital-ballistics
D = $(DESTDIR)$(PREFIX)

.PHONY: all install love

all:

install:
	install -d "$(DESTDIR)$(DATA)" "$(D)/bin"
	install -m644 *.lua bg_tail.png logo_nobg.png icon.png whitrabt.ttf "$(DESTDIR)$(DATA)"
	sed 's|@DATADIR@|$(DATA)|' dist/orbital-ballistics.in > "$(D)/bin/orbital-ballistics"
	chmod 755 "$(D)/bin/orbital-ballistics"
	install -Dm644 dist/$(ID).desktop -t "$(D)/share/applications"
	install -Dm644 dist/$(ID).metainfo.xml -t "$(D)/share/metainfo"
	install -Dm644 dist/$(ID).svg -t "$(D)/share/icons/hicolor/scalable/apps"
	install -Dm644 LICENSE dist/LICENSE.whitrabt.txt -t "$(D)/share/licenses/orbital-ballistics"

# a single file to play with LÖVE on any system
love:
	rm -f orbital-ballistics.love
	zip -q9 orbital-ballistics.love *.lua bg_tail.png logo_nobg.png icon.png whitrabt.ttf LICENSE dist/LICENSE.whitrabt.txt
