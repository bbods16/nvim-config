// $(PROBLEM)  [$(JUDGE) - $(CONTEST)]
// $(URL)  |  {TL: $(TIMELIM) ms, ML: $(MEMLIM) MB}
#include <bits/stdc++.h>
using namespace std;

using ll = long long;
using vi = vector<int>;
using pii = pair<int, int>;

#ifdef LOCAL
template <class A, class B> ostream& operator<<(ostream& o, const pair<A, B>& p);
template <class T> requires requires(const T& t) { t.begin(); } && (!is_constructible_v<string, T>)
ostream& operator<<(ostream& o, const T& v) { o << '{'; bool f = true; for (const auto& x : v) o << (f ? "" : ", ") << x, f = false; return o << '}'; }
template <class A, class B> ostream& operator<<(ostream& o, const pair<A, B>& p) { return o << '(' << p.first << ", " << p.second << ')'; }
void dbg_out() { cerr << endl; }
template <class H, class... T> void dbg_out(const H& h, const T&... t) { cerr << h; if constexpr (sizeof...(t)) cerr << " | "; dbg_out(t...); }
#define dbg(...) cerr << "[" << #__VA_ARGS__ << "] = ", dbg_out(__VA_ARGS__)
#else
#define dbg(...)
#endif

void solve() {
	
}

int main() {
	ios::sync_with_stdio(false);
	cin.tie(nullptr);
	int t = 1;
	cin >> t; // delete this line for single-test problems
	while (t--) solve();
}
