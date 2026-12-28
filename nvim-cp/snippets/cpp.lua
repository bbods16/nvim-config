-- ~/.config/nvim-cp/snippets/cpp.lua
local ls = require("luasnip")
local s, t, i, f = ls.snippet, ls.text_node, ls.insert_node, ls.function_node
local fmt = require("luasnip.extras.fmt").fmt

local function L(str) return vim.split(str, "\n", { plain = true }) end
local function same(n) return f(function(a) return a[1][1] end, { n }) end -- mirror node n

local DBG = [=[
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
#endif]=]

local HEAD = [=[
#include <bits/stdc++.h>
using namespace std;

using ll = long long;
using vi = vector<int>;
using pii = pair<int, int>;

]=] .. DBG .. "\n\nvoid solve() {\n\t"

local MAIN = [=[

}

int main() {
	ios::sync_with_stdio(false);
	cin.tie(nullptr);
]=]

return {
	s("cp", { t(L(HEAD)), i(0), t(L(MAIN .. "\tint t;\n\tcin >> t;\n\twhile (t--) solve();\n}")) }),
	s("cp1", { t(L(HEAD)), i(0), t(L(MAIN .. "\tsolve();\n}")) }),
	s("fori", fmt([[
for (int {} = 0; {} < {}; ++{}) {{
	{}
}}]], { i(1, "i"), same(1), i(2, "n"), same(1), i(0) })),
	s("forr", fmt([[
for (int {} = {} - 1; {} >= 0; --{}) {{
	{}
}}]], { i(1, "i"), i(2, "n"), same(1), same(1), i(0) })),
	s("all", fmt("{}.begin(), {}.end()", { i(1, "v"), same(1) })),
	s("yes", fmt([[cout << ({} ? "YES\n" : "NO\n");]], { i(1, "cond") })),
	s("dbg", { t(L(DBG)) }),
	s("modpow", { t(L([=[
ll modpow(ll base, ll exp, ll mod) {
	ll res = 1 % mod;
	base %= mod;
	if (base < 0) base += mod;
	for (; exp > 0; exp >>= 1, base = base * base % mod)
		if (exp & 1) res = res * base % mod;
	return res;
}]=])) }),
	s("dsu", { t(L([=[
struct DSU {
	vector<int> p, sz;
	DSU(int n) : p(n), sz(n, 1) { iota(p.begin(), p.end(), 0); }
	int find(int x) { return p[x] == x ? x : p[x] = find(p[x]); }
	bool unite(int a, int b) {
		a = find(a), b = find(b);
		if (a == b) return false;
		if (sz[a] < sz[b]) swap(a, b);
		p[b] = a, sz[a] += sz[b];
		return true;
	}
	bool same(int a, int b) { return find(a) == find(b); }
	int size(int x) { return sz[find(x)]; }
};]=])) }),
	s("seg", { t(L([=[
struct Seg { // iterative, 0-indexed, point set + range query [l, r)
	using T = ll;
	static constexpr T ID = 0;              // identity
	static T op(T a, T b) { return a + b; } // combine (order-safe)
	int n;
	vector<T> t;
	Seg(int n) : n(n), t(2 * n, ID) {}
	Seg(const vector<T>& a) : Seg(int(a.size())) {
		copy(a.begin(), a.end(), t.begin() + n);
		for (int i = n - 1; i > 0; --i) t[i] = op(t[2 * i], t[2 * i + 1]);
	}
	void set(int i, T v) {
		for (t[i += n] = v; i >>= 1;) t[i] = op(t[2 * i], t[2 * i + 1]);
	}
	T query(int l, int r) {
		T L = ID, R = ID;
		for (l += n, r += n; l < r; l >>= 1, r >>= 1) {
			if (l & 1) L = op(L, t[l++]);
			if (r & 1) R = op(t[--r], R);
		}
		return op(L, R);
	}
};]=])) }),
	s("bfs", fmt([[
vector<int> dist({}, -1);
queue<int> q;
dist[{}] = 0;
q.push({});
while (!q.empty()) {{
	int u = q.front();
	q.pop();
	for (int v : {}[u])
		if (dist[v] == -1) {{
			dist[v] = dist[u] + 1;
			q.push(v);
		}}
}}]], { i(1, "n"), i(2, "0"), same(2), i(3, "adj") })),
	s("dfs", fmt([[
vector<bool> vis({}, false);
auto dfs = [&](auto&& self, int u) -> void {{
	vis[u] = true;
	for (int v : {}[u])
		if (!vis[v]) self(self, v);
	{}
}};
dfs(dfs, {});]], { i(1, "n"), i(2, "adj"), i(0), i(3, "0") })),
}
