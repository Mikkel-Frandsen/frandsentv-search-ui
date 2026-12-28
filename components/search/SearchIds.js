.pragma library
// Request numbers for the search. They live in a shared library, not in
// SearchPage, so closing or recreating the page never restarts the count.
var last = 0
function next() { return ++last }
