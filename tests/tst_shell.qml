import QtQuick
import QtTest
import "../package/contents/ui/shell.js" as Shell

TestCase {
    name: "Shell"

    function test_quote() {
        compare(Shell.quote("plain"), "'plain'");
        compare(Shell.quote("two words"), "'two words'");
        compare(Shell.quote("it's"), "'it'\\''s'", "a quote ends the word, is escaped, and starts it again");
        compare(Shell.quote("$(rm -rf x) `x` \"y\""), "'$(rm -rf x) `x` \"y\"'", "nothing else is special inside single quotes");
        compare(Shell.quote(""), "''");
    }
}
