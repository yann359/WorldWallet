"""Choose release media without changing the build, test or verification gates."""
import argparse
import re
from pathlib import Path

from check_version import VERSION, full_tag, git
from collect_screenshots import screen_ids


# Direct view changes only. Supply explicit IDs for visible changes in shared components.
VIEWS = {
    "WalletHome": "02,06", "WalletEditor": "03,05", "WalletDetail": "04",
    "ExchangeHome": "07", "CurrencyPicker": "08", "TransactionsHome": "09",
    "EntryDetail": "10", "EntryEditor": "11,12", "SettingsHome": "13,17",
    "CalculatorView": "14", "FeeViews": "15", "InvestmentPlanView": "16",
    "TransactionReport": "09,18,19", "DashboardAnalysis": "18", "StatementView": "19",
}


def affected(paths):
    ids = set()
    for path in paths:
        if path.startswith(("WorldWallet/Features/", "WorldWallet/Components/")) and path.endswith(".swift"):
            ids.update(screen_ids(VIEWS.get(Path(path).stem, "")))
    return sorted(ids)


def plan(tag, full, screens):
    # A tag's mode is immutable, including when dispatching the workflow again.
    if tag:
        full = full_tag(tag)
        screens = "auto"
    if full:
        return "release", []
    if screens != "auto":
        return "light", screen_ids(screens)
    previous = next((t for t in git("tag", "--merged", "HEAD", "--sort=-version:refname").splitlines()
                     if t != tag and re.fullmatch(f"v{VERSION}", t)), None)
    paths = git("diff", "--name-only", previous, "HEAD", "--", "WorldWallet").splitlines() if previous else []
    settings = "WorldWallet/Features/Settings/SettingsHome.swift"
    if settings in paths and git("diff", "--diff-filter=M", "--name-only", previous, "HEAD", "--", settings):
        def without_version(ref):
            return re.sub(r'\?\? "' + VERSION + '"', '?? ""', git("show", f"{ref}:{settings}"))
        if without_version(previous) == without_version("HEAD"):
            paths.remove(settings)
    ids = affected(paths)
    if "17" in ids:
        marker = "private struct QuickEntrySettings:"
        old = git("show", f"{previous}:{settings}").partition(marker)[2]
        def visible(text):
            return re.sub(r"        #if !WW_RESCUE\n        \.onChange\(of: preferred\).*?\n        #endif\n", "", text)
        if old and visible(old) == visible(git("show", f"HEAD:{settings}").partition(marker)[2]):
            ids.remove("17")
    return "light", ids


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", default="")
    parser.add_argument("--full", action="store_true")
    parser.add_argument("--screens", default="auto")
    args = parser.parse_args()
    mode, ids = plan(args.tag, args.full, args.screens)
    print(f"mode={mode}")
    print(f"screens={','.join(ids)}")
