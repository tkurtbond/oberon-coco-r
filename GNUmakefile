# Build Coco/R with poc, the Peaseblossom Oberon compiler:
#
#   make          build build/pococo
#   make test     check that pococo regenerates its own scanner and parser
#                 (src/CocoS.Mod, src/CocoP.Mod from src/Coco.ATG)
#                 unchanged; its messages and traces on the grammars in
#                 tests/, and on bad command lines, and that each of its
#                 messages is tested (tests/messages.txt) and in the
#                 Reference Manual (docs/reference-manual.md); the
#                 scanner and parser it generates for
#                 tests/states.ATG and tests/parser.ATG, and the
#                 scanners that read UTF-8 (tests/uni.ATG); the sets
#                 (tests/SetTest.Mod); several grammars in one process
#                 (tests/TwiceTest.Mod); finding the installed frames;
#                 the man page; that the examples in examples/,
#                 Taste and the User Manual's among them, generate,
#                 compile and run and give the output expected; that
#                 each code block the User Manual (docs/user-manual.md)
#                 quotes is in the file it names (tests/quotes.awk);
#                 that the parser for poc's Oberon-2 (examples/oberon2,
#                 PLAN.md E7) reports what it should, with and without
#                 -strict, and reads pococo's sources and, if POCSRC
#                 names a directory, poc's (default ../Peaseblossom/src)
#                 without a message; and that the hand-written target
#                 in target/calc (PLAN.md D3.1) compiles and runs
#   make test-oc  the same tests with pococo, and all they compile, built
#                 under poc's -OC size model (32-bit INTEGER, 64-bit
#                 LONGINT; PLAN.md E4.2), in a copy of the tree in
#                 build-oc/tree, so that the expected outputs, which
#                 name build/, serve for both
#   make install  install pococo, its man page and the frames under
#                 PREFIX (default ~/.local), below DESTDIR if it is set
#   make uninstall
#   make clean
#
# poc writes its .sym, .ll and .o files beside the sources it compiles, so
# it runs in build/, where the sources are symlinked.
#
# CocoS.Mod and CocoP.Mod are generated: after a change to Coco.ATG or
# the frames, regenerate them with
#   build/pococo -frames frames -o src src/Coco.ATG

POC ?= poc
# poc's own sources, which the parser for poc's Oberon-2 (PLAN.md E7)
# must read, with and without -strict; skipped if it is not a directory
POCSRC ?= $(abspath ../Peaseblossom/src)
# pounicode (PLAN.md D8), for pococo and the scanners that read UTF-8
POCLIBDIR ?= $(HOME)/.local/lib/poc
POCFLAGS = -library-path $(POCLIBDIR)
BUILDDIR = build
OCDIR = build-oc
MODULES = BitSet CharSet CRF Tab DFA ParserGen CocoS CocoP Coco CocoMap CocoMain
SOURCES = $(addprefix src/,$(addsuffix .Mod,$(MODULES)))
COCO = $(BUILDDIR)/pococo
OUT = $(BUILDDIR)/out

# where make install puts things (PLAN.md D9.6); pococo looks for a frame
# in FRAMESDIR last, unless $$POCOCO_FRAMES names another directory
PREFIX ?= $(HOME)/.local
BINDIR = $(PREFIX)/bin
FRAMESDIR = $(PREFIX)/share/pococo/frames
MAN1DIR = $(PREFIX)/share/man/man1
CONFIG = $(BUILDDIR)/PococoConfig.Mod

.PHONY: all test test-oc test-target install uninstall clean FORCE

all: $(COCO)

$(COCO): $(SOURCES) $(CONFIG)
	mkdir -p $(BUILDDIR)
	cd $(BUILDDIR) && for m in $(MODULES); do ln -sf ../src/$$m.Mod .; done
	cd $(BUILDDIR) && $(POC) $(POCFLAGS) -o pococo CocoMain.Mod

# PococoConfig.framesDir, the installed frames; rewritten only when
# FRAMESDIR changes, so that pococo is rebuilt only then
$(CONFIG): FORCE
	mkdir -p $(BUILDDIR)
	printf '(* Written by make: where make install puts the frames (PLAN.md D9.6). *)\nMODULE PococoConfig;\nCONST framesDir* = "%s";\nEND PococoConfig.\n' \
	  '$(FRAMESDIR)' > $(CONFIG).new
	if cmp -s $(CONFIG).new $(CONFIG); then rm -f $(CONFIG).new; else mv $(CONFIG).new $(CONFIG); fi

install: $(COCO)
	install -d $(DESTDIR)$(BINDIR) $(DESTDIR)$(FRAMESDIR) $(DESTDIR)$(MAN1DIR)
	install -m 755 $(COCO) $(DESTDIR)$(BINDIR)/pococo
	install -m 644 frames/Parser.FRM frames/Scanner.FRM $(DESTDIR)$(FRAMESDIR)/
	install -m 644 man/pococo.1 $(DESTDIR)$(MAN1DIR)/pococo.1

uninstall:
	rm -f $(DESTDIR)$(BINDIR)/pococo $(DESTDIR)$(MAN1DIR)/pococo.1
	rm -f $(DESTDIR)$(FRAMESDIR)/Parser.FRM $(DESTDIR)$(FRAMESDIR)/Scanner.FRM
	-rmdir $(DESTDIR)$(FRAMESDIR) $(DESTDIR)$(PREFIX)/share/pococo

# The grammars that must read without errors, and those whose messages
# or traces are checked (PLAN.md D4.3-D4.5)
GOOD = src/Coco.ATG examples/calc/Calc.ATG examples/context/Ctx.ATG \
	examples/include/Incl.ATG examples/taste/Taste.ATG \
	examples/ast/Taste.ATG examples/oberon2/Oberon2.ATG examples/c/C.ATG \
	examples/java/Java.ATG \
	$(foreach d,$(EXAMPLES),$(wildcard examples/$(d)/*.ATG))
# The User Manual's examples (PLAN.md D9.5): each directory in examples/
# has a grammar, a main module XMain.Mod, and inputs, each with the
# output it gives, its errors and its status, in expected-input.txt
EXAMPLES = first scanner errors recovery resolvers ignorecase
CHECKED = open-comment sections syntax errors noprod unreach circular \
	underiv ll1 trace dfa states parser chars badchars decls order actions \
	open-action open-attrs open-string options after-end \
	resolvers open-resolver uni latin1 input semantic noscanner nogram sync \
	widths

# The tests find no installed frames, unless a test says otherwise
test: export POCOCO_FRAMES =

# The bootstrap: pococo generates CocoS.Mod and CocoP.Mod again, byte for
# byte, also from Coco.ATG with CR LF and with CR line ends (PLAN.md D3.2)
test: $(COCO) test-target
	rm -rf $(BUILDDIR)/boot && mkdir -p $(BUILDDIR)/boot
	$(COCO) -frames frames -o $(BUILDDIR)/boot src/Coco.ATG > /dev/null
	cmp src/CocoS.Mod $(BUILDDIR)/boot/CocoS.Mod
	cmp src/CocoP.Mod $(BUILDDIR)/boot/CocoP.Mod
	for e in crlf cr; do \
	  rm -rf $(BUILDDIR)/boot-$$e && mkdir -p $(BUILDDIR)/boot-$$e && \
	  if [ $$e = crlf ]; then sed 's/$$/\r/' src/Coco.ATG; else tr '\n' '\r' < src/Coco.ATG; fi \
	    > $(BUILDDIR)/boot-$$e/Coco.ATG && \
	  cp src/Copyright.frame $(BUILDDIR)/boot-$$e/ && \
	  $(COCO) -frames frames $(BUILDDIR)/boot-$$e/Coco.ATG > /dev/null && \
	  cmp src/CocoS.Mod $(BUILDDIR)/boot-$$e/CocoS.Mod && \
	  cmp src/CocoP.Mod $(BUILDDIR)/boot-$$e/CocoP.Mod || exit 1; \
	done
	# messages and traces; the traces go to GrammarTrace.txt (PLAN.md
	# D7.6), which is shown after the messages and then removed
	rm -rf $(OUT) && mkdir -p $(OUT)
	for g in $(GOOD); do $(COCO) -frames frames -o $(OUT) $$g; echo "status $$?"; done 2>&1 \
	  | diff tests/expected-good.txt -
	for g in $(CHECKED); do \
	  ($(COCO) -frames frames -o $(OUT) tests/$$g.ATG; echo "status $$?"; \
	   for f in $(OUT)/*Trace.txt; do \
	     if [ -e $$f ]; then echo "-- `basename $$f`"; cat $$f; rm -f $$f; fi; \
	   done) 2>&1 \
	    | diff tests/expected-$$g.txt - || exit 1; \
	done
	# Coco/R's test suite, translated to pococo's notation (PLAN.md E9.1,
	# tests/testsuite/README.md): messages and traces, as above
	for f in tests/testsuite/*.ATG; do \
	  ($(COCO) -frames frames -o $(OUT) $$f; echo "status $$?"; \
	   for t in $(OUT)/*Trace.txt; do \
	     if [ -e $$t ]; then echo "-- `basename $$t`"; cat $$t; rm -f $$t; fi; \
	   done) 2>&1 \
	    | diff tests/testsuite/expected-`basename $$f .ATG`.txt - || exit 1; \
	done
	# errors and warnings on standard error, the rest on standard output
	( echo "-- ll1, standard output"; \
	  $(COCO) -frames frames -o $(OUT) tests/ll1.ATG 2>/dev/null; \
	  echo "-- ll1, standard error"; \
	  $(COCO) -frames frames -o $(OUT) tests/ll1.ATG 2>&1 >/dev/null; \
	  echo "-- syntax, standard output"; \
	  $(COCO) -frames frames -o $(OUT) tests/syntax.ATG 2>/dev/null; \
	  echo "-- syntax, standard error"; \
	  $(COCO) -frames frames -o $(OUT) tests/syntax.ATG 2>&1 >/dev/null; \
	  echo "-- no grammar, standard output"; $(COCO) 2>/dev/null; \
	  echo "-- no grammar, standard error"; $(COCO) 2>&1 >/dev/null; \
	  echo "-- -h, standard output"; $(COCO) -h 2>/dev/null; \
	  echo "-- -h, standard error"; $(COCO) -h 2>&1 >/dev/null; \
	  true ) | diff tests/expected-streams.txt -
	# $$checkEOF: on unless the grammar turns it off, as options.ATG does
	grep -q 'Expect(0)' $(OUT)/ProgP.Mod
	! grep -q 'Expect(0)' $(OUT)/OptP.Mod
	# a grammar with more than 32767 nodes and DFA states, which pococo
	# handles under -O2 as well (PLAN.md B7)
	mkdir -p $(BUILDDIR)/big && awk 'BEGIN { printf "COMPILER Big\nTOKENS\n  t = \""; \
	  for (i = 0; i < 33000; i++) printf "a"; printf "\".\nPRODUCTIONS\nBig = t"; \
	  for (i = 0; i < 33000; i++) printf " \"b\""; print ".\nEND Big." }' > $(BUILDDIR)/big/Big.ATG
	$(COCO) -frames frames -o $(BUILDDIR)/big $(BUILDDIR)/big/Big.ATG > /dev/null
	# the scanner and parser generated for states.ATG and parser.ATG, and
	# the scanners for chars.ATG and decls.ATG
	cd $(OUT) && ln -sf ../../tests/ScanTest.Mod . && $(POC) $(POCFLAGS) -o scantest ScanTest.Mod
	($(OUT)/scantest tests/states.txt 2>&1; echo "status $$?") | diff tests/expected-scan.txt -
	cd $(OUT) && ln -sf ../../tests/ParseTest.Mod . && $(POC) $(POCFLAGS) -o parsetest ParseTest.Mod
	($(OUT)/parsetest tests/parse.txt 2>&1; echo "status $$?") | diff tests/expected-parse.txt -
	($(OUT)/parsetest tests/parse-eof.txt 2>&1; echo "status $$?") | diff tests/expected-parse-eof.txt -
	cd $(OUT) && ln -sf ../../tests/CharsTest.Mod . && $(POC) $(POCFLAGS) -o charstest CharsTest.Mod
	($(OUT)/charstest tests/chars.txt 2>&1; echo "status $$?") | diff tests/expected-chars-scan.txt -
	cd $(OUT) && ln -sf ../../tests/DeclsTest.Mod . && $(POC) $(POCFLAGS) -o declstest DeclsTest.Mod
	($(OUT)/declstest tests/decls.txt 2>&1; echo "status $$?") | diff tests/expected-decls-scan.txt -
	# scanners that read code points (PLAN.md D8): uni.ATG's reads UTF-8;
	# uni-raw.ATG, the same grammar in UTF-8 with a byte order mark, gives
	# the same modules; with -input detect, uni.txt is read as Latin-1,
	# and as UTF-8 after a byte order mark
	cd $(OUT) && ln -sf ../../tests/UniTest.Mod . && $(POC) $(POCFLAGS) -o unitest UniTest.Mod
	($(OUT)/unitest tests/uni.txt 2>&1; echo "status $$?") | diff tests/expected-uni-scan.txt -
	# the same from a Source that gives a few bytes at a time, splitting
	# characters, tokens and CR LF, and from standard input (PLAN.md E12)
	sed 's/$$/\r/' tests/uni.txt > $(OUT)/uni-crlf.txt
	for f in tests/uni.txt $(OUT)/uni-crlf.txt; do \
	  $(OUT)/unitest $$f > $(OUT)/uni-whole.txt 2>&1 && \
	  for n in 1 2 3 5; do $(OUT)/unitest $$f $$n 2>&1 | diff $(OUT)/uni-whole.txt - || exit 1; done && \
	  cat $$f | $(OUT)/unitest - 2>&1 | diff $(OUT)/uni-whole.txt - || exit 1; \
	done
	rm -rf $(BUILDDIR)/uni && mkdir -p $(BUILDDIR)/uni/raw $(BUILDDIR)/uni/det
	$(COCO) -frames frames -o $(BUILDDIR)/uni/raw tests/uni-raw.ATG > /dev/null
	for m in UniS UniP; do cmp $(OUT)/$$m.Mod $(BUILDDIR)/uni/raw/$$m.Mod || exit 1; done
	$(COCO) -frames frames -o $(BUILDDIR)/uni/det -input detect -module Det tests/uni.ATG > /dev/null 2>&1
	sed 's/UniS\([.,;]\)/DetScanner\1/g; s/UniTest/DetTest/g' tests/UniTest.Mod > $(BUILDDIR)/uni/det/DetTest.Mod
	cd $(BUILDDIR)/uni/det && $(POC) $(POCFLAGS) -o dettest DetTest.Mod
	printf '\357\273\277' | cat - tests/uni.txt > $(BUILDDIR)/uni/bom.txt
	( echo "-- no byte order mark"; $(BUILDDIR)/uni/det/dettest tests/uni.txt; \
	  echo "-- byte order mark"; $(BUILDDIR)/uni/det/dettest $(BUILDDIR)/uni/bom.txt ) 2>&1 \
	  | diff tests/expected-uni-detect.txt -
	# a byte order mark split between reads, and one in standard input
	# (PLAN.md E12)
	( echo "-- no byte order mark"; $(BUILDDIR)/uni/det/dettest tests/uni.txt 1; \
	  echo "-- byte order mark"; $(BUILDDIR)/uni/det/dettest $(BUILDDIR)/uni/bom.txt 1 ) 2>&1 \
	  | diff tests/expected-uni-detect.txt -
	( echo "-- no byte order mark"; cat tests/uni.txt | $(BUILDDIR)/uni/det/dettest -; \
	  echo "-- byte order mark"; cat $(BUILDDIR)/uni/bom.txt | $(BUILDDIR)/uni/det/dettest - ) 2>&1 \
	  | diff tests/expected-uni-detect.txt -
	# -input overrides $$input, with a warning; -encoding utf8 reads a
	# Latin-1 grammar as UTF-8, which it is not; values they do not take
	# are errors; latin1.ATG's GLOBAL text is copied whole (PLAN.md D8.4)
	( $(COCO) -frames frames -o $(BUILDDIR)/uni -input bytes tests/uni.ATG; echo "status $$?"; \
	  $(COCO) -frames frames -o $(BUILDDIR)/uni -encoding utf8 tests/latin1.ATG; echo "status $$?"; \
	  $(COCO) -frames frames -o $(BUILDDIR)/uni -encoding latin1 tests/latin1.ATG; echo "status $$?"; \
	  $(COCO) -input wide tests/uni.ATG; echo "status $$?"; \
	  $(COCO) -encoding utf16 tests/uni.ATG; echo "status $$?"; \
	  grep -a caf $(OUT)/LatinP.Mod ) 2>&1 | diff tests/expected-input-flags.txt -
	# the command line's errors, and a directory that cannot be written
	# (PLAN.md D9.2, B4)
	( for o in -frames -o -trace -module -input -encoding; do \
	    $(COCO) $$o; echo "status $$?"; \
	  done; \
	  $(COCO) -z tests/nogram.ATG; echo "status $$?"; \
	  $(COCO) tests/nogram.ATG tests/sync.ATG; echo "status $$?"; \
	  $(COCO) -trace Q tests/nogram.ATG; echo "status $$?"; \
	  $(COCO) -map tests/nogram.ATG; echo "status $$?"; \
	  $(COCO) -frames frames -o $(BUILDDIR)/no/such/dir examples/calc/Calc.ATG; \
	  echo "status $$?" ) 2>&1 | diff tests/expected-cmdline.txt -
	test ! -e $(BUILDDIR)/no
	# each of pococo's messages is in the expected output of a test
	grep -v '^#' tests/messages.txt | grep . | while IFS='	' read -r f m; do \
	  grep -qF -- "$$m" tests/$$f || { echo "no \"$$m\" in tests/$$f"; exit 1; }; \
	done
	# and each is explained in the Reference Manual
	grep -v '^#' tests/messages.txt | grep . | while IFS='	' read -r f m; do \
	  grep -qF -- "$$m" docs/reference-manual.md || { echo "no \"$$m\" in docs/reference-manual.md"; exit 1; }; \
	done
	cd $(BUILDDIR) && ln -sf ../tests/SetTest.Mod . && $(POC) $(POCFLAGS) -o settest SetTest.Mod
	$(BUILDDIR)/settest | diff tests/expected-sets.txt -
	# several grammars in one process (PLAN.md D4.6)
	rm -rf $(BUILDDIR)/twice && mkdir -p $(BUILDDIR)/twice/1 $(BUILDDIR)/twice/2
	cd $(BUILDDIR) && ln -sf ../tests/TwiceTest.Mod . && $(POC) $(POCFLAGS) -o twicetest TwiceTest.Mod
	($(BUILDDIR)/twicetest $(BUILDDIR)/twice 2>&1; echo "status $$?") | diff tests/expected-twice.txt -
	for m in CalcS CalcP; do cmp $(OUT)/$$m.Mod $(BUILDDIR)/twice/1/$$m.Mod || exit 1; done
	for m in CalcS CalcP CocoS CocoP; do cmp $(OUT)/$$m.Mod $(BUILDDIR)/twice/2/$$m.Mod || exit 1; done
	test `ls $(BUILDDIR)/twice/2 | wc -l` -eq 4  # none from the runs with errors
	# frames (PLAN.md D7.4): each looked for in -frames, then beside the
	# grammar; Copyright.frame copied first; the old modules kept as .old;
	# a frame without -->begin or a marker is an error, and writes nothing
	rm -rf $(BUILDDIR)/frames && mkdir -p $(BUILDDIR)/frames/f $(BUILDDIR)/frames/g \
	  $(BUILDDIR)/frames/nobegin $(BUILDDIR)/frames/nomarker
	cp frames/Parser.FRM $(BUILDDIR)/frames/f/
	cp examples/calc/Calc.ATG frames/Scanner.FRM tests/frames/Copyright.frame $(BUILDDIR)/frames/g/
	$(COCO) -frames $(BUILDDIR)/frames/f $(BUILDDIR)/frames/g/Calc.ATG > /dev/null 2>&1
	for m in CalcS CalcP; do \
	  cat tests/frames/Copyright.frame $(OUT)/$$m.Mod | cmp - $(BUILDDIR)/frames/g/$$m.Mod || exit 1; \
	done
	test ! -e $(BUILDDIR)/frames/g/CalcP.Mod.old
	$(COCO) -frames $(BUILDDIR)/frames/f $(BUILDDIR)/frames/g/Calc.ATG > /dev/null 2>&1
	for m in CalcS CalcP; do cmp $(BUILDDIR)/frames/g/$$m.Mod $(BUILDDIR)/frames/g/$$m.Mod.old || exit 1; done
	sed '/^-->begin$$/d' frames/Parser.FRM > $(BUILDDIR)/frames/nobegin/Parser.FRM
	sed 's/^-->pragmas//' frames/Parser.FRM > $(BUILDDIR)/frames/nomarker/Parser.FRM
	cp frames/Scanner.FRM $(BUILDDIR)/frames/nobegin/
	cp frames/Scanner.FRM $(BUILDDIR)/frames/nomarker/
	rm -rf $(BUILDDIR)/frames/out && mkdir -p $(BUILDDIR)/frames/out
	for d in nobegin nomarker; do \
	  $(COCO) -frames $(BUILDDIR)/frames/$$d -o $(BUILDDIR)/frames/out examples/calc/Calc.ATG; echo "status $$?"; \
	done 2>&1 | diff tests/expected-frames.txt -
	test -z "`ls $(BUILDDIR)/frames/out`"
	# the installed frames (PLAN.md D9.6): make install, below DESTDIR;
	# pococo finds the frames there last, through POCOCO_FRAMES, and
	# names them when it does not
	rm -rf $(BUILDDIR)/inst $(BUILDDIR)/frames/i && mkdir -p $(BUILDDIR)/frames/i
	$(MAKE) -s install DESTDIR=$(CURDIR)/$(BUILDDIR)/inst > /dev/null
	cp examples/calc/Calc.ATG $(BUILDDIR)/frames/i/
	POCOCO_FRAMES=$(BUILDDIR)/inst$(FRAMESDIR) $(BUILDDIR)/inst$(BINDIR)/pococo $(BUILDDIR)/frames/i/Calc.ATG > /dev/null 2>&1
	for m in CalcS CalcP; do cmp $(OUT)/$$m.Mod $(BUILDDIR)/frames/i/$$m.Mod || exit 1; done
	(POCOCO_FRAMES=$(BUILDDIR)/nowhere $(COCO) -frames $(BUILDDIR)/frames/f -o $(BUILDDIR)/frames/out \
	  examples/calc/Calc.ATG; echo "status $$?"; \
	 POCOCO_FRAMES=$(BUILDDIR)/nowhere $(COCO) -o $(BUILDDIR)/frames/out $(BUILDDIR)/frames/i/Calc.ATG; \
	 echo "status $$?") 2>&1 | diff tests/expected-frames-installed.txt -
	cmp man/pococo.1 $(BUILDDIR)/inst$(MAN1DIR)/pococo.1
	test -z "`ls $(BUILDDIR)/frames/out`"
	# the man page (PLAN.md D9.6): mandoc finds nothing to warn of, and
	# its SYNOPSIS is pococo's usage lines
	mandoc -T lint -W warning man/pococo.1
	mandoc -T ascii -O width=1000 man/pococo.1 | col -bx \
	  | awk '/^SYNOPSIS/ { f = 1; next } /^[A-Z]/ { f = 0 } f' \
	  | tr -s ' \n' ' ' | sed 's/^ //; s/ $$//; $$a\' > $(BUILDDIR)/synopsis.txt
	$(COCO) -h 2>&1 | sed 's/^usage: //' | tr -s ' \n' ' ' | sed 's/^ //; s/ $$//; $$a\' \
	  | diff - $(BUILDDIR)/synopsis.txt
	# trace files (PLAN.md D7.6): named after the grammar or the -module
	# prefix, in the output directory; none for a run without traces,
	# which leaves an old one alone; -x and -s as -trace X and -trace F;
	# a letter -trace does not know is a usage error
	rm -rf $(BUILDDIR)/trace && mkdir -p $(BUILDDIR)/trace
	echo old > $(BUILDDIR)/trace/CalcTrace.txt
	( $(COCO) -frames frames -o $(BUILDDIR)/trace -trace AP tests/trace.ATG; echo "status $$?"; \
	  $(COCO) -frames frames -o $(BUILDDIR)/trace examples/calc/Calc.ATG; echo "status $$?"; \
	  $(COCO) -frames frames -o $(BUILDDIR)/trace -module Pre -trace s examples/calc/Calc.ATG; echo "status $$?"; \
	  $(COCO) -frames frames -o $(BUILDDIR)/trace -module Xs -x -s examples/calc/Calc.ATG; echo "status $$?"; \
	  $(COCO) -frames frames -o $(BUILDDIR)/trace -trace AQ examples/calc/Calc.ATG; echo "status $$?"; \
	  ls $(BUILDDIR)/trace | grep Trace ) 2>&1 | diff tests/expected-trace-run.txt -
	test "`cat $(BUILDDIR)/trace/CalcTrace.txt`" = old
	grep -q "^Symbol Table:" $(BUILDDIR)/trace/PreTrace.txt
	grep -q "^Cross reference list:" $(BUILDDIR)/trace/XsTrace.txt
	grep -q "^First & follow symbols:" $(BUILDDIR)/trace/XsTrace.txt
	# the traces of trace.ATG differ from C#'s only where PLAN.md D4.3
	# says: the lines of SYNC, ANY, [ and { nodes, and the order of the
	# cross reference list
	diff tests/expected-trace-cs.txt $(BUILDDIR)/trace/TraceTrace.txt | diff tests/expected-trace-cs.diff -
	# module names (PLAN.md D7.5): $$module=prefix and -module prefix name
	# the modules prefixScanner and prefixParser, and -module overrides
	# $$module with a warning; an empty prefix is none; a prefix that is
	# not an identifier is an error, and nothing is written
	rm -rf $(BUILDDIR)/module
	for d in pre arg none bad badarg; do mkdir -p $(BUILDDIR)/module/$$d; done
	for d in pre arg badarg; do sed '1a $$module=Pre' examples/calc/Calc.ATG > $(BUILDDIR)/module/$$d/Calc.ATG; done
	sed '1a $$module=' examples/calc/Calc.ATG > $(BUILDDIR)/module/none/Calc.ATG
	sed '1a $$module=a.b' examples/calc/Calc.ATG > $(BUILDDIR)/module/bad/Calc.ATG
	for d in pre arg none bad badarg; do \
	  case $$d in arg) m="-module Calc";; badarg) m="-module 9x";; *) m="";; esac; \
	  $(COCO) -frames frames $$m $(BUILDDIR)/module/$$d/Calc.ATG; echo "status $$?"; \
	done 2>&1 | diff tests/expected-module.txt -
	test "`ls $(BUILDDIR)/module/pre | tr '\n' ' '`" = "Calc.ATG PreParser.Mod PreScanner.Mod "
	test "`ls $(BUILDDIR)/module/arg | tr '\n' ' '`" = "Calc.ATG CalcParser.Mod CalcScanner.Mod "
	test "`ls $(BUILDDIR)/module/none | tr '\n' ' '`" = "Calc.ATG CalcP.Mod CalcS.Mod "
	test "`ls $(BUILDDIR)/module/bad $(BUILDDIR)/module/badarg | grep -c Mod`" -eq 0
	for x in pre:Pre arg:Calc; do \
	  d=$${x%:*}; m=$${x#*:}; \
	  sed "s/CalcS\([.,;]\)/$${m}Scanner\1/g; s/CalcP\([.,;]\)/$${m}Parser\1/g" examples/calc/CalcMain.Mod \
	    > $(BUILDDIR)/module/$$d/CalcMain.Mod && \
	  (cd $(BUILDDIR)/module/$$d && $(POC) $(POCFLAGS) -o calcmain CalcMain.Mod) && \
	  $(BUILDDIR)/module/$$d/calcmain examples/calc/in.txt | diff examples/calc/expected.txt - || exit 1; \
	done
	# the examples
	rm -rf $(BUILDDIR)/calc $(BUILDDIR)/context $(BUILDDIR)/include $(BUILDDIR)/taste
	mkdir -p $(BUILDDIR)/calc $(BUILDDIR)/context $(BUILDDIR)/include $(BUILDDIR)/taste
	cp examples/calc/Calc.ATG examples/calc/CalcMain.Mod $(BUILDDIR)/calc/
	cd $(BUILDDIR)/calc && ../pococo -frames ../../frames Calc.ATG > /dev/null
	cd $(BUILDDIR)/calc && $(POC) $(POCFLAGS) -o calcmain CalcMain.Mod
	for f in in in-crlf in-cr; do \
	  $(BUILDDIR)/calc/calcmain examples/calc/$$f.txt | diff examples/calc/expected.txt - || exit 1; \
	done
	for f in in-nul open bad big; do \
	  ($(BUILDDIR)/calc/calcmain examples/calc/$$f.txt 2>&1; echo "status $$?") \
	    | diff examples/calc/expected-$$f.txt - || exit 1; \
	done
	# the same from standard input, through a pipe, where the messages
	# have no file name; and an input longer than the buffer starts
	# with, and one typed a line at a time (PLAN.md E12)
	for f in in in-crlf in-cr; do \
	  cat examples/calc/$$f.txt | $(BUILDDIR)/calc/calcmain | diff examples/calc/expected.txt - || exit 1; \
	done
	for f in in-nul open bad big; do \
	  sed "s|^examples/calc/$$f.txt:||" examples/calc/expected-$$f.txt > $(BUILDDIR)/calc/expected-$$f.txt && \
	  (cat examples/calc/$$f.txt | $(BUILDDIR)/calc/calcmain 2>&1; echo "status $$?") \
	    | diff $(BUILDDIR)/calc/expected-$$f.txt - || exit 1; \
	done
	for i in $$(seq 100); do cat examples/calc/expected.txt; done > $(BUILDDIR)/calc/expected-long.txt
	for i in $$(seq 100); do cat examples/calc/in.txt; done | $(BUILDDIR)/calc/calcmain \
	  | diff $(BUILDDIR)/calc/expected-long.txt -
	tests/interactive.sh $(BUILDDIR)/calc/calcmain | diff tests/expected-interactive.txt -
	ln -sf ../../$(TARGET)/PeekTest.Mod $(BUILDDIR)/calc/
	cd $(BUILDDIR)/calc && $(POC) $(POCFLAGS) -o peektest PeekTest.Mod
	$(BUILDDIR)/calc/peektest | diff $(TARGET)/expected-peek.txt -
	# -lines and -map (PLAN.md E18): poc's messages about Calc.ATG's
	# code, broken in a copy, name their places in the grammar, on an
	# action's first line and on the line after; without -lines they
	# come through as they are
	rm -rf $(BUILDDIR)/lines && mkdir -p $(BUILDDIR)/lines
	sed 's/p\.results)/p.resultz)/; s/maxNumber THEN/maxNumbr THEN/; s/END \.)/END; w := TRUE .)/' \
	  examples/calc/Calc.ATG > $(BUILDDIR)/lines/Calc.ATG
	cp examples/calc/CalcMain.Mod $(BUILDDIR)/lines/
	cd $(BUILDDIR)/lines && ../pococo -lines -frames ../../frames Calc.ATG > /dev/null
	cd $(BUILDDIR)/lines && $(POC) $(POCFLAGS) -o calcmain CalcMain.Mod 2> raw.txt; \
	  ../pococo -map < raw.txt | diff ../../tests/expected-lines.txt -
	cd $(BUILDDIR)/lines && ../pococo -frames ../../frames Calc.ATG > /dev/null
	cd $(BUILDDIR)/lines && $(POC) $(POCFLAGS) -o calcmain CalcMain.Mod 2> raw.txt; \
	  ../pococo -map < raw.txt | diff raw.txt -
	cp examples/context/Ctx.ATG examples/context/CtxMain.Mod $(BUILDDIR)/context/
	cd $(BUILDDIR)/context && ../pococo -frames ../../frames Ctx.ATG > /dev/null
	cd $(BUILDDIR)/context && $(POC) $(POCFLAGS) -o ctxmain CtxMain.Mod
	$(BUILDDIR)/context/ctxmain examples/context/in.txt | diff examples/context/expected.txt -
	cp examples/include/Incl.ATG examples/include/InclMain.Mod $(BUILDDIR)/include/
	cd $(BUILDDIR)/include && ../pococo -frames ../../frames Incl.ATG > /dev/null
	cd $(BUILDDIR)/include && $(POC) $(POCFLAGS) -o inclmain InclMain.Mod
	for f in main bad loop; do \
	  ($(BUILDDIR)/include/inclmain examples/include/$$f.txt 2>&1; echo "status $$?") \
	    | diff examples/include/expected-$$f.txt - || exit 1; \
	done
	# Taste (PLAN.md D9.1): its program's input from a file, from
	# standard input, and its errors
	cp examples/taste/Taste.ATG examples/taste/TasteMain.Mod examples/taste/CodeGen.Mod $(BUILDDIR)/taste/
	cd $(BUILDDIR)/taste && ../pococo -frames ../../frames Taste.ATG > /dev/null
	cd $(BUILDDIR)/taste && $(POC) $(POCFLAGS) -o taste TasteMain.Mod
	$(BUILDDIR)/taste/taste examples/taste/Test.TAS examples/taste/Taste.IN | diff examples/taste/expected.txt -
	$(BUILDDIR)/taste/taste examples/taste/Test.TAS < examples/taste/Taste.IN | diff examples/taste/expected.txt -
	for c in bad.TAS "div.TAS examples/taste/div.IN" "Test.TAS examples/taste/short.IN" \
	    "Test.TAS examples/taste/nofile.IN" nofile.TAS; do \
	  set -- $$c; $(BUILDDIR)/taste/taste examples/taste/$$1 $$2 2>&1; echo "status $$?"; \
	done | diff examples/taste/expected-errors.txt -
	# Taste parsed into a tree (PLAN.md E8): its output and its errors
	rm -rf $(BUILDDIR)/ast && mkdir -p $(BUILDDIR)/ast
	cp examples/ast/Taste.ATG examples/ast/TasteMain.Mod examples/ast/AST.Mod $(BUILDDIR)/ast/
	cd $(BUILDDIR)/ast && ../pococo -frames ../../frames Taste.ATG > /dev/null
	cd $(BUILDDIR)/ast && $(POC) $(POCFLAGS) -o ast TasteMain.Mod
	$(BUILDDIR)/ast/ast examples/ast/Test.TAS | diff examples/ast/expected.txt -
	for c in bad.TAS syntax.TAS nofile.TAS ""; do \
	  $(BUILDDIR)/ast/ast $${c:+examples/ast/$$c} 2>&1; echo "status $$?"; \
	done | diff examples/ast/expected-errors.txt -
	# C, whose resolvers ask a table of the type names in scope (PLAN.md
	# E10): the names declared, and its errors
	rm -rf $(BUILDDIR)/c && mkdir -p $(BUILDDIR)/c
	cp examples/c/C.ATG examples/c/CMain.Mod $(BUILDDIR)/c/
	cd $(BUILDDIR)/c && ../pococo -frames ../../frames C.ATG > /dev/null
	cd $(BUILDDIR)/c && $(POC) $(POCFLAGS) -o c CMain.Mod
	$(BUILDDIR)/c/c -d examples/c/types.c | diff examples/c/expected.txt -
	for c in types.c badparams.c badinit.c badcast.c badspec.c recover.c nofile.c ""; do \
	  $(BUILDDIR)/c/c $${c:+examples/c/$$c} 2>&1; echo "status $$?"; \
	done | diff examples/c/expected-errors.txt -
	# Java 1.4, whose resolvers only peek at the tokens ahead (PLAN.md
	# E13): the declarations, and the errors in modifiers, statements
	# and syntax
	rm -rf $(BUILDDIR)/java && mkdir -p $(BUILDDIR)/java
	cp examples/java/Java.ATG examples/java/JavaMain.Mod $(BUILDDIR)/java/
	cd $(BUILDDIR)/java && ../pococo -frames ../../frames Java.ATG > /dev/null
	cd $(BUILDDIR)/java && $(POC) $(POCFLAGS) -o javaparse JavaMain.Mod
	$(BUILDDIR)/java/javaparse -d examples/java/Shapes.java | diff examples/java/expected.txt -
	for j in Shapes.java badmods.java badstats.java badsyntax.java recover.java nofile.java ""; do \
	  $(BUILDDIR)/java/javaparse $${j:+examples/java/$$j} 2>&1; echo "status $$?"; \
	done | diff examples/java/expected-errors.txt -
	# the User Manual's examples
	for d in $(EXAMPLES); do \
	  rm -rf $(BUILDDIR)/ex-$$d && mkdir -p $(BUILDDIR)/ex-$$d && \
	  cp examples/$$d/*.ATG examples/$$d/*Main.Mod $(BUILDDIR)/ex-$$d/ && \
	  (cd $(BUILDDIR)/ex-$$d && ../pococo -frames ../../frames *.ATG > /dev/null && \
	   $(POC) $(POCFLAGS) -o main *Main.Mod) || exit 1; \
	  for f in examples/$$d/*.txt; do \
	    case $$f in */expected-*) continue;; esac; \
	    ($(BUILDDIR)/ex-$$d/main $$f 2>&1; echo "status $$?") \
	      | diff examples/$$d/expected-$${f##*/} - || exit 1; \
	  done; \
	done
	# poc's Oberon-2 (PLAN.md E7): each input with and without -strict;
	# pococo's sources and poc's, which have no errors either way
	rm -rf $(BUILDDIR)/ex-oberon2 && mkdir -p $(BUILDDIR)/ex-oberon2
	cp examples/oberon2/Oberon2.ATG examples/oberon2/Oberon2Main.Mod $(BUILDDIR)/ex-oberon2/
	cd $(BUILDDIR)/ex-oberon2 && ../pococo -frames ../../frames Oberon2.ATG > /dev/null
	cd $(BUILDDIR)/ex-oberon2 && $(POC) $(POCFLAGS) -o main Oberon2Main.Mod
	for f in Plain Syntax Foreign Names Own Bad Recover; do \
	  for m in "" -strict; do \
	    echo "== $$f$${m:+ $$m}"; \
	    $(BUILDDIR)/ex-oberon2/main $$m examples/oberon2/$$f.Mod 2>&1; echo "status $$?"; \
	  done; \
	done | diff examples/oberon2/expected.txt -
	$(BUILDDIR)/ex-oberon2/main $(SOURCES) 2>&1 | diff /dev/null -
	if [ -d "$(POCSRC)" ]; then \
	  find "$(POCSRC)" -name '*.Mod' | sort > $(BUILDDIR)/ex-oberon2/pocsrc.txt && \
	  $(BUILDDIR)/ex-oberon2/main `cat $(BUILDDIR)/ex-oberon2/pocsrc.txt` 2>&1 | diff /dev/null - && \
	  $(BUILDDIR)/ex-oberon2/main -strict `cat $(BUILDDIR)/ex-oberon2/pocsrc.txt` 2>&1 | diff /dev/null - && \
	  echo "read `wc -l < $(BUILDDIR)/ex-oberon2/pocsrc.txt` files of $(POCSRC)"; \
	else echo "POCSRC: $(POCSRC) is not a directory; poc's sources not read"; fi
	# the code the User Manual quotes is in the files it names
	awk -f tests/quotes.awk docs/user-manual.md
	@echo "all tests passed"

# PLAN.md D3.1: the scanner and parser the new frames are to generate,
# written by hand
TARGET = target/calc
test-target:
	rm -rf $(BUILDDIR)/target
	mkdir -p $(BUILDDIR)/target
	cd $(BUILDDIR)/target && for m in CalcS CalcP CalcMain PeekTest; do ln -sf ../../$(TARGET)/$$m.Mod .; done
	cd $(BUILDDIR)/target && $(POC) $(POCFLAGS) -o calcmain CalcMain.Mod && $(POC) $(POCFLAGS) -o peektest PeekTest.Mod
	cd $(TARGET) && ../../$(BUILDDIR)/target/calcmain in.txt crlf.txt cr.txt | diff expected.txt -
	cd $(TARGET) && (../../$(BUILDDIR)/target/calcmain bad.txt 2>&1; echo "status $$?") | diff expected-bad.txt -
	cd $(TARGET) && (../../$(BUILDDIR)/target/calcmain open.txt 2>&1; echo "status $$?") | diff expected-open.txt -
	$(BUILDDIR)/target/peektest | diff $(TARGET)/expected-peek.txt -

# the tests under -OC (PLAN.md E4.2), in a copy of the tree without
# .git and the build directories
test-oc:
	rm -rf $(OCDIR) && mkdir -p $(OCDIR)/tree
	tar -cf - --exclude=./.git --exclude=./$(BUILDDIR) --exclude=./$(OCDIR) . \
	  | tar -xf - -C $(OCDIR)/tree
	$(MAKE) -C $(OCDIR)/tree test POCFLAGS="$(POCFLAGS) -OC" POCSRC="$(POCSRC)"
	@echo "all tests passed under -OC"

clean:
	rm -rf $(BUILDDIR) $(OCDIR)
