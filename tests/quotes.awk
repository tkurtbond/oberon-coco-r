# awk -f tests/quotes.awk doc.md: each code block in doc.md that comes
# right after a line "<!-- file: path -->" must be in the file path,
# word for word, as whole lines; path is from the top of the sources.
# A wrong quote, or a file that cannot be read, gives a message and
# status 1 (PLAN.md D9.5).

/^<!-- file: [^ ]+ -->$/ { want = $3; marked = 1; next }

marked && /^```/ { inblock = 1; block = ""; start = FNR + 1; marked = 0; next }

inblock && /^```$/ { inblock = 0; check(); next }

inblock { block = block $0 "\n"; next }

{ marked = 0 }

function check(  content, line, n) {
	content = "\n"; n = 0
	while ((getline line < want) > 0) { content = content line "\n"; n++ }
	close(want)
	if (n == 0) {
		print FILENAME ":" start ": cannot read " want; bad = 1
	} else if (index(content, "\n" block) == 0) {
		print FILENAME ":" start ": not in " want; bad = 1
	}
	checked++
}

END {
	if (checked == 0) { print FILENAME ": no quotes checked"; bad = 1 }
	exit bad
}
