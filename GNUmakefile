# Build Coco/R with poc, the Peaseblossom Oberon compiler:
#
#   make          build build/coco
#   make test     check that coco regenerates its own scanner and parser
#                 (CRS.Mod, CRP.Mod from CR.ATG) unchanged, that the
#                 examples in examples/calc, examples/context (PLAN.md
#                 B3) and examples/include (D3.7) generate, compile and run,
#                 and that the hand-written target in target/calc (PLAN.md
#                 D3.1) compiles and runs; and test-next
#   make next     build build/next/coco, the C# design (PLAN.md D4), from
#                 next/: build/coco generates its scanner and parser
#   make test-next  check build/next/coco's messages on the grammars here,
#                 run the scanner it generates from next/tests/states.ATG
#                 (next/tests/ScanTest.Mod), and test next/'s sets
#                 (next/tests/SetTest.Mod)
#   make clean
#
# poc writes its .sym, .ll and .o files beside the sources it compiles, so
# it runs in build/, where the sources are symlinked.

POC ?= poc
BUILDDIR = build
MODULES = Sets CRS CRT CRA CRX CRP CRF Coco
SOURCES = $(addprefix src/,$(addsuffix .Mod,$(MODULES)))

.PHONY: all next test test-target test-next clean

all: $(BUILDDIR)/coco

$(BUILDDIR)/coco: $(SOURCES)
	mkdir -p $(BUILDDIR)
	cd $(BUILDDIR) && for m in $(MODULES); do ln -sf ../src/$$m.Mod .; done
	cd $(BUILDDIR) && $(POC) -o coco Coco.Mod

# PLAN.md D4.1: the new Coco, built in build/next from next/, with the
# scanner and parser that V2.2 Coco generates from next/Coco.ATG, and
# src/CRF.Mod
NEXTDIR = $(BUILDDIR)/next
NEXT_MODULES = BitSet CharSet Tab DFA ParserGen Coco CocoMain
NEXT_SOURCES = $(addprefix next/,$(addsuffix .Mod,$(NEXT_MODULES)))

next: $(NEXTDIR)/coco

$(NEXTDIR)/coco: $(BUILDDIR)/coco next/Coco.ATG $(NEXT_SOURCES) src/CRF.Mod src/Parser.FRM src/Scanner.FRM
	rm -rf $(NEXTDIR)
	mkdir -p $(NEXTDIR)
	$(BUILDDIR)/coco -frames src -o $(NEXTDIR) next/Coco.ATG > /dev/null
	cd $(NEXTDIR) && for m in $(NEXT_MODULES); do ln -sf ../../next/$$m.Mod .; done
	cd $(NEXTDIR) && ln -sf ../../src/CRF.Mod . && $(POC) -o coco CocoMain.Mod

# The grammars that must read without errors, those with errors,
NEXT_GOOD = next/Coco.ATG src/CR.ATG examples/calc/Calc.ATG \
	examples/context/Ctx.ATG examples/include/Incl.ATG
# and those whose messages or traces are checked (PLAN.md D4.3-D4.5)
NEXT_BAD = tests/open-comment.ATG tests/sections.ATG tests/syntax.ATG \
	next/tests/errors.ATG next/tests/noprod.ATG next/tests/unreach.ATG \
	next/tests/circular.ATG next/tests/underiv.ATG next/tests/ll1.ATG \
	next/tests/trace.ATG next/tests/dfa.ATG next/tests/states.ATG \
	next/tests/parser.ATG

test-next: $(NEXTDIR)/coco
	rm -rf $(NEXTDIR)/out && mkdir -p $(NEXTDIR)/out
	for g in $(NEXT_GOOD); do $(NEXTDIR)/coco -frames src -o $(NEXTDIR)/out $$g; echo "status $$?"; done 2>&1 \
	  | diff next/tests/expected-good.txt -
	for g in $(NEXT_BAD); do \
	  ($(NEXTDIR)/coco -frames src -o $(NEXTDIR)/out $$g; echo "status $$?") 2>&1 \
	    | diff next/tests/expected-`basename $$g .ATG`.txt - || exit 1; \
	done
	cd $(NEXTDIR)/out && ln -sf ../../../next/tests/ScanTest.Mod . && $(POC) -o scantest ScanTest.Mod
	($(NEXTDIR)/out/scantest next/tests/states.txt 2>&1; echo "status $$?") | diff next/tests/expected-scan.txt -
	cd $(NEXTDIR)/out && ln -sf ../../../next/tests/ParseTest.Mod . && $(POC) -o parsetest ParseTest.Mod
	($(NEXTDIR)/out/parsetest next/tests/parse.txt 2>&1; echo "status $$?") | diff next/tests/expected-parse.txt -
	cd $(NEXTDIR) && ln -sf ../../next/tests/SetTest.Mod . && $(POC) -o settest SetTest.Mod
	$(NEXTDIR)/settest | diff next/tests/expected-sets.txt -
	# several grammars in one process (PLAN.md D4.6)
	rm -rf $(NEXTDIR)/twice && mkdir -p $(NEXTDIR)/twice/1 $(NEXTDIR)/twice/2
	cd $(NEXTDIR) && ln -sf ../../next/tests/TwiceTest.Mod . && $(POC) -o twicetest TwiceTest.Mod
	($(NEXTDIR)/twicetest $(NEXTDIR)/twice 2>&1; echo "status $$?") | diff next/tests/expected-twice.txt -
	for m in CalcS CalcP; do cmp $(NEXTDIR)/out/$$m.Mod $(NEXTDIR)/twice/1/$$m.Mod || exit 1; done
	for m in CalcS CalcP CocoS CocoP; do cmp $(NEXTDIR)/out/$$m.Mod $(NEXTDIR)/twice/2/$$m.Mod || exit 1; done
	test `ls $(NEXTDIR)/twice/2 | wc -l` -eq 4  # none from the runs with errors
	# the fixed point (PLAN.md D4.5): a coco built from the CocoS.Mod and
	# CocoP.Mod that the new coco wrote into out/ writes them again
	rm -rf $(NEXTDIR)/fix && mkdir -p $(NEXTDIR)/fix/gen
	cp $(NEXTDIR)/out/CocoS.Mod $(NEXTDIR)/out/CocoP.Mod $(NEXTDIR)/fix/
	cd $(NEXTDIR)/fix && for m in $(NEXT_MODULES); do ln -sf ../../../next/$$m.Mod .; done
	cd $(NEXTDIR)/fix && ln -sf ../../../src/CRF.Mod . && $(POC) -o coco CocoMain.Mod
	$(NEXTDIR)/fix/coco -frames src -o $(NEXTDIR)/fix/gen next/Coco.ATG > /dev/null
	cmp $(NEXTDIR)/out/CocoS.Mod $(NEXTDIR)/fix/gen/CocoS.Mod
	cmp $(NEXTDIR)/out/CocoP.Mod $(NEXTDIR)/fix/gen/CocoP.Mod

# PLAN.md D3.2: CR.ATG is also run with CR LF and with CR line ends, and
# must give the same modules.
test: $(BUILDDIR)/coco test-target test-next
	rm -rf $(BUILDDIR)/boot $(BUILDDIR)/calc $(BUILDDIR)/context $(BUILDDIR)/include
	mkdir -p $(BUILDDIR)/boot $(BUILDDIR)/calc $(BUILDDIR)/context $(BUILDDIR)/include
	$(BUILDDIR)/coco -o $(BUILDDIR)/boot src/CR.ATG
	cmp src/CRS.Mod $(BUILDDIR)/boot/CRS.Mod
	cmp src/CRP.Mod $(BUILDDIR)/boot/CRP.Mod
	for e in crlf cr; do \
	  rm -rf $(BUILDDIR)/boot-$$e && mkdir -p $(BUILDDIR)/boot-$$e && \
	  if [ $$e = crlf ]; then sed 's/$$/\r/' src/CR.ATG; else tr '\n' '\r' < src/CR.ATG; fi \
	    > $(BUILDDIR)/boot-$$e/CR.ATG && \
	  $(BUILDDIR)/coco -frames src $(BUILDDIR)/boot-$$e/CR.ATG > /dev/null && \
	  cmp src/CRS.Mod $(BUILDDIR)/boot-$$e/CRS.Mod && \
	  cmp src/CRP.Mod $(BUILDDIR)/boot-$$e/CRP.Mod || exit 1; \
	done
	cp examples/calc/Calc.ATG examples/calc/CalcMain.Mod $(BUILDDIR)/calc/
	cd $(BUILDDIR)/calc && ../coco -frames ../../src Calc.ATG
	cd $(BUILDDIR)/calc && $(POC) -o calcmain CalcMain.Mod
	for f in in in-crlf in-cr; do \
	  $(BUILDDIR)/calc/calcmain examples/calc/$$f.txt | diff examples/calc/expected.txt - || exit 1; \
	done
	for f in in-nul open bad big; do \
	  ($(BUILDDIR)/calc/calcmain examples/calc/$$f.txt 2>&1; echo "status $$?") \
	    | diff examples/calc/expected-$$f.txt - || exit 1; \
	done
	ln -sf ../../$(TARGET)/PeekTest.Mod $(BUILDDIR)/calc/
	cd $(BUILDDIR)/calc && $(POC) -o peektest PeekTest.Mod
	$(BUILDDIR)/calc/peektest | diff $(TARGET)/expected-peek.txt -
	for g in open-comment syntax sections; do \
	  ($(BUILDDIR)/coco -frames src -o $(BUILDDIR) tests/$$g.ATG; echo "status $$?") 2>&1 \
	    | diff tests/expected-$$g.txt - || exit 1; \
	done
	cp examples/context/Ctx.ATG examples/context/CtxMain.Mod $(BUILDDIR)/context/
	cd $(BUILDDIR)/context && ../coco -frames ../../src Ctx.ATG > /dev/null
	cd $(BUILDDIR)/context && $(POC) -o ctxmain CtxMain.Mod
	$(BUILDDIR)/context/ctxmain examples/context/in.txt | diff examples/context/expected.txt -
	cp examples/include/Incl.ATG examples/include/InclMain.Mod $(BUILDDIR)/include/
	cd $(BUILDDIR)/include && ../coco -frames ../../src Incl.ATG > /dev/null
	cd $(BUILDDIR)/include && $(POC) -o inclmain InclMain.Mod
	for f in main bad loop; do \
	  ($(BUILDDIR)/include/inclmain examples/include/$$f.txt 2>&1; echo "status $$?") \
	    | diff examples/include/expected-$$f.txt - || exit 1; \
	done
	@echo "all tests passed"

# PLAN.md D3.1: the scanner and parser the new frames are to generate,
# written by hand
TARGET = target/calc
test-target:
	rm -rf $(BUILDDIR)/target
	mkdir -p $(BUILDDIR)/target
	cd $(BUILDDIR)/target && for m in CalcS CalcP CalcMain PeekTest; do ln -sf ../../$(TARGET)/$$m.Mod .; done
	cd $(BUILDDIR)/target && $(POC) -o calcmain CalcMain.Mod && $(POC) -o peektest PeekTest.Mod
	cd $(TARGET) && ../../$(BUILDDIR)/target/calcmain in.txt crlf.txt cr.txt | diff expected.txt -
	cd $(TARGET) && (../../$(BUILDDIR)/target/calcmain bad.txt 2>&1; echo "status $$?") | diff expected-bad.txt -
	cd $(TARGET) && (../../$(BUILDDIR)/target/calcmain open.txt 2>&1; echo "status $$?") | diff expected-open.txt -
	$(BUILDDIR)/target/peektest | diff $(TARGET)/expected-peek.txt -

clean:
	rm -rf $(BUILDDIR)
