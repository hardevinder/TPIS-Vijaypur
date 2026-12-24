#!/usr/bin/env python3
"""Writes the parity, role and API documents from source.

  TPIS_INVENTORY=/tmp/inv.jsonl flutter test --name '^rows ' \
      test/features/pages_smoke_test.dart
  python3 -I tool/parity_matrix.py /tmp/inv.jsonl <apple Features dir> \
      <web src dir> <git commit of the original app>

The inventory is recorded by opening every page, so roles and endpoints are
what the app really uses. The web decisions below are reviewed by hand.
"""
import collections, glob, json, re, subprocess, sys

inv_path, apple, web, base = sys.argv[1:5]
root = __file__.rsplit("/tool/", 1)[0]
read = lambda p: open(p, encoding="utf-8").read()
inv = {j["route"]: j for j in map(json.loads, open(inv_path))}
alias = dict(re.findall(r"'(/[^']+)':\s*'(/[^']+)'",
    re.search(r"routeAliases = \{(.*?)\n\};", read(root + "/lib/features/shell/native_routes.dart"), re.S)[1]))
low = {k.lower(): k for k in inv}
def find(r):
    r = alias.get(r, r)
    return low.get(r.lower())

R = r'"(/[a-z][\w/-]*)"'
apple_routes = set(re.findall(R, read(apple + "/Shell/DrawerModels.swift")))
apple_routes |= set(re.findall(R, read(apple + "/Shell/DashboardRouteResolver.swift")))
for f in glob.glob(apple + "/Resources/ResourceCatalog*.swift"):
    apple_routes |= set(re.findall(r'route:\s*"(/[^"]+)"', read(f)))
app = read(web + "/App.js")
web_routes = set(re.findall(r'path="(/[^"]*)"', app))
redirect = {m[0]: m[1] for m in re.findall(r'path="(/[^"]*)"\s+element=\{<Navigate\s+to="([^"]+)"', app)}
old = set(re.findall(r"'(/[a-zA-Z0-9/_-]+)'",
    subprocess.run(["git", "-C", root, "show", base + ":lib/main.dart"], capture_output=True, text=True, check=True).stdout))

# Same function at another Android address.
SAME = {
 "/accounts-dashboard": "/accounts", "/attendance-summary": "/coordinator/attendance-summary",
 "/coordinator-digital-diaries": "/coordinator/digital-diary", "/diary-feed": "/diaries", "/diary/:id": "/diaries",
 "/digital-diary": "/teacher/diary", "/employee-payslips": "/my-payslips", "/hr-leave-requests": "/hr/leave-requests",
 "/leave-requests": "/teacher/leave-requests", "/library-dashboard": "/library/reports", "/mark-attendance": "/teacher/attendance",
 "/my-assignments": "/assignments", "/my-invigilation": "/teacher/invigilation-duties", "/school-chat/moderation": "/chat-moderation",
 "/student-360/:studentId": "/student-360", "/student-assignments": "/assignments", "/student-attendance": "/attendance",
 "/student-circulars": "/circulars", "/student-fee": "/fee-details", "/student-timetable-display": "/timetable",
 "/syllabus-approval": "/coordinator/syllabus-approvals", "/teacher-substituted-listing": "/teacher/substituted",
 "/teacher-substitution-listing": "/teacher/substitutions", "/combined-teacher-substitution": "/teacher/substitutions",
 "/transport-attendance": "/driver", "/settings/personalization": "/settings", "/reports/student/:admissionNumber": "/student-360",
 "/substitution": "/coordinator/substitutions", "/edit-profile": "/profile", "/combined-timetable": "/coordinator/timetable",
}
NA = {
 "/": "Redirect", "/login": "The app's own sign-in page", "/enquiry": "Public web form", "/direct-pay": "Public payment page opened from a link",
 "/student-fee/direct-pay/*": "Public payment page", "/student-fee/direct-pay/payment-success": "Payment return page",
 "/student-fee/payment-success": "Payment return page", "/receipt/:slipId": "Print layout; Android opens the receipt PDF",
 "/entrance-exam": "For applicants, who are not one of the 19 app roles", "/alumni-engagement": "College module", "/placement-cell": "College module",
 "/naac-iqac": "College module", "/research-publications": "College module", "/lecture-attendance": "College module (subject lectures)",
 "/student-lecture-attendance": "College module (subject lectures)", "/report-builder": "Desktop drag-and-drop designer",
 "/reports/result-report-designer": "Desktop print designer; Android produces the finished result PDFs",
}
MISSING = {
 "/fee-payments": ("Hostel and other fee payments: refund and cancel", "Medium", "/fee-payments", "Money movement; needs a tested approval flow first"),
 "/lesson-plans/:lessonPlanId/evaluations": ("Lesson plan evaluations (create and mark)", "Medium", "/lesson-plan-evaluations", "Large editor; web only for now"),
 "/lesson-plans/:lessonPlanId/student-evaluations/:evaluationId/results": ("Lesson plan evaluation results", "Medium", "/lesson-plan-evaluations/{id}/results", "Depends on the editor above"),
}
ADDED = [  # not routes
 ("All", "My Space", "Session, branch and role switching", "/branches; /rbac/me", "Emulator (mock API)", ""),
 ("All", "My Space", "Biometric or PIN app lock", "—", "Automated: timing only", "Fingerprint prompt not tested on a device"),
 ("All", "My Space", "Favourites, recent pages, Android app shortcuts", "—", "Automated", "Launcher shortcuts not tested on a device"),
 ("All", "Communication", "Notification centre with categories, search and links", "Firebase messages", "Automated: routing", "History is kept on the device; the server has no history API"),
 ("All", "Communication", "School Chat (search, groups, reactions, attachments, receipts)", "/api/school-chat; Socket.IO", "Emulator: list and thread. Automated: message merge", "Live socket not tested against a real server"),
 ("All", "My Space", "Global search", "/api/global-search", "Automated", ""),
 ("Staff", "My Space", "Barcode and QR scanning in forms and search", "—", "Automated: page opens", "Camera not tested on a device"),
 ("All", "My Space", "Offline reading of timetable, calendar, circulars and similar", "saved GET answers", "Emulator (mock API)", "Fees, results, health, chat and profiles are never saved"),
 ("All", "My Space", "Notice when any part of a page failed to load", "all GET requests", "Emulator (mock API)", ""),
 ("All", "My Space", "In-app PDF and image viewer", "authenticated downloads", "Automated", ""),
]
rows, counts = [], collections.Counter()
def add(*c): rows.append(c); counts[c[9]] += 1
label = {"superadmin": "Superadmin", "admin": "Admin"}
def roles(x):
    return "All 19" if len(x) == 19 else ", ".join(r.replace("_", " ") for r in x)
web_of = collections.defaultdict(set)
for w in web_routes:
    t = find(w) or find(redirect.get(w, "")) or find(SAME.get(w, ""))
    if t: web_of[t].add(w)
apple_of = {find(a) for a in apple_routes if find(a)}
old_of = {find(o) for o in old if find(o)}
esc = lambda s: str(s).replace("|", "/")
for r, j in sorted(inv.items(), key=lambda kv: (kv[1]["module"], kv[0])):
    was = r in old_of
    writes = "; ".join(j["calls"][:4]) + (f"; +{len(j['calls']) - 4} more" if len(j["calls"]) > 4 else "")
    add(roles(j["roles"]), j["module"], j["title"] or r.strip("/").replace("/", " ").replace("-", " ").title(), f"`{r}`" if was else "No",
        "Yes" if r in apple_of else "No", "Yes" if r in web_of else "No", writes or "loads on demand", "Role guard + server",
        "High" if r in apple_of else "Medium", "Already implemented" if was else "Implemented and verified",
        "Automated (mock API)", "")
for w in sorted(web_routes):
    if find(w) or find(redirect.get(w, "")) or find(SAME.get(w, "")): continue
    if w in SAME: sys.exit(f"SAME target of {w} does not exist: {SAME[w]}")
    if w in redirect: continue
    name = w.strip("/").replace("/", " ").replace("-", " ").title()
    if w in MISSING:
        t, p, api, why = MISSING[w]; add("See web", "Web only", t, "No", "No", f"`{w}`", api, "Server", p, "Missing", "—", why)
    elif w in NA or "college" in w:
        add("—", "Web only", name or "/", "No", "No", f"`{w}`", "—", "—", "—", "Not applicable to mobile", "—", NA.get(w, "College module"))
    else: sys.exit(f"Unreviewed web page: {w}")
for who, mod, what, api, test, limit in ADDED:
    add(who, mod, what, "No", "Partly", "Partly", api, "Server", "High", "Implemented and verified", test, limit)
done = counts["Implemented and verified"] + counts["Already implemented"]
total = done + counts["Missing"] + counts["Requires improvement"] + counts["Blocked"] + counts["Backend unavailable"]
a_total = {find(a) or a for a in apple_routes}; a_done = {x for x in a_total if x in inv}
head = f"""# Android feature parity matrix

Generated by `tool/parity_matrix.py` from the app, the Apple source and the web source. Do not edit by hand.

**What the statuses mean here.** *Implemented and verified*: added in this work and opened automatically with
mock server answers (empty, filled, failing and malformed). *Already implemented*: was in the app before and
passes the same check. Neither means tested on a real phone or against the live server, which was not done.

| Measure | Count |
|---|---|
| Rows | {len(rows)} |
""" + "".join(f"| {k} | {v} |\n" for k, v in counts.most_common()) + f"""| **Parity: done ÷ applicable** | **{done} / {total} = {100 * done / total:.1f}%** |
| Apple addresses available on Android | {len(a_done)} / {len(a_total)} |

Apple addresses without an Android page: {', '.join(f'`{x}`' for x in sorted(a_total - a_done)) or 'none'}.
This counts pages, not every button on them.

| Role | Module | Feature | Existing Android | Apple | Web | Backend API (reads seen) | Required permissions | Priority | Android status | Testing status | Limitations |
|---|---|---|---|---|---|---|---|---|---|---|---|
"""
open(root + "/docs/ANDROID_FEATURE_PARITY_MATRIX.md", "w").write(head + "".join("| " + " | ".join(map(esc, r)) + " |\n" for r in rows))

order = "superadmin admin principal academic_coordinator department_hod teacher examination accounts hr admission frontoffice librarian inventoryadmin storeincharge labincharge health_staff transport driver student".split()
seen = {r for j in inv.values() for r in j["roles"]}
assert seen == set(order), seen ^ set(order)
short = [o.replace("academic_coordinator", "coordinator").replace("department_hod", "HOD").replace("_staff", "") for o in order]
out = f"""# Android role and permission matrix

Generated by `tool/parity_matrix.py`. ● means the role can open the page in the app.

How access is decided:

1. The page's role list (from the web route guards and the Apple app).
2. The server's per-user permissions (`GET /rbac/me`), when enforcement is on for that module.
3. **The server checks every request.** The app only hides what would be refused.

Admin works as superadmin except for portal theme, users, class co-scholastic mapping, website manager, access control and role permissions.

| Pages per role | """ + " | ".join(short) + " |\n|---|" + "---|" * len(order) + "\n| Count | " + " | ".join(str(sum(o in j["roles"] for j in inv.values())) for o in order) + " |\n"
for mod in sorted({j["module"] for j in inv.values()}):
    out += f"\n## {mod}\n\n| Page | " + " | ".join(short) + " |\n|---|" + "---|" * len(order) + "\n"
    for r, j in sorted(inv.items()):
        if j["module"] == mod: out += f"| `{r}` | " + " | ".join("●" if o in j["roles"] else "" for o in order) + " |\n"
open(root + "/docs/ANDROID_ROLE_PERMISSION_MATRIX.md", "w").write(out)

out = f"""# Android API mapping

Generated by `tool/parity_matrix.py`. "Reads" were recorded by opening each page against a mock server.
Requests made only after choosing a filter or pressing a button are not listed here; they are in the source file of the page.
Record pages (`lib/features/resources/catalog/`) list their create, update, delete and action addresses next to each other.

Every request goes through `AppHttpClient`, which adds the selected branch (`X-Branch-Id`), times out, never retries, and ends the session on 401.
Base address: `Constants.apiBase`, or `--dart-define=API_BASE=...` for a test server.

| Page | Built as | Reads |
|---|---|---|
"""
for r, j in sorted(inv.items()): out += f"| `{r}` | {j['kind']} | {'<br>'.join('`' + c + '`' for c in j['calls']) or 'on demand'} |\n"
open(root + "/docs/ANDROID_API_MAPPING.md", "w").write(out)
print(dict(counts), f"{done}/{total} = {100 * done / total:.1f}%", "apple", len(a_done), len(a_total), a_total - a_done, "old", len(old_of))
