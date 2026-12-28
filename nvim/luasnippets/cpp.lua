-- Your C++ snippets. In a .cpp file, type the short name and press Enter.
--
--   parse("name", [[ the code to insert ]]),
--
-- $1, $2 ...  places the cursor stops (Tab goes to the next one)
-- ${1:n}      a stop that already has "n" filled in
-- $0          where the cursor ends up
-- A real dollar sign is written \$

return {
  -- base: the libraries plus an empty main
  parse("base", [[
#include <bits/stdc++.h>
using namespace std;

int main() {
  $0
  return 0;
}]]),

  -- lib: one include line
  parse("lib", [[#include <${1:vector}>]]),
    parse("readfile", [[
ifstream file("${1:input.txt}");
if (!file) {
  cerr << "Could not open file";
  return 1;
}
string line;
while (getline(file, line)) {
  $0
}]]),
}
