# Installs the game for the love command (LÖVE 11.5). There is nothing to build.
PREFIX ?= /usr/local
ID = io.github.mandarancio.Planetary_Ballistics
DATA = $(PREFIX)/share/planetary-ballistics
D = $(DESTDIR)$(PREFIX)

.PHONY: all install love

all:

install:
	install -d "$(DESTDIR)$(DATA)" "$(D)/bin"
	install -m644 *.lua bg_tail.png logo_nobg.png icon.png whitrabt.ttf "$(DESTDIR)$(DATA)"
	sed 's|@DATADIR@|$(DATA)|' dist/planetary-ballistics.in > "$(D)/bin/planetary-ballistics"
	chmod 755 "$(D)/bin/planetary-ballistics"
	install -Dm644 dist/$(ID).desktop -t "$(D)/share/applications"
	install -Dm644 dist/$(ID).metainfo.xml -t "$(D)/share/metainfo"
	install -Dm644 dist/$(ID).svg -t "$(D)/share/icons/hicolor/scalable/apps"
	install -Dm644 LICENSE dist/LICENSE.whitrabt.txt -t "$(D)/share/licenses/planetary-ballistics"

# a single file to play with LÖVE on any system
love:
	rm -f planetary-ballistics.love
	zip -q9 planetary-ballistics.love *.lua bg_tail.png logo_nobg.png icon.png whitrabt.ttf LICENSE dist/LICENSE.whitrabt.txt
