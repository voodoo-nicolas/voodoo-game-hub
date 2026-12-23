"""A new reviewer unlock code for a standalone app: prints the code ONCE and the line for config.gd.
    python tools/solo_review.py <game id>
The repo is public, so config.gd SOLO holds only the SHA-256 of "<package>:<code>". Give the code
to the owner (Play Console > App access); never commit it, never put it on the board."""
import hashlib, secrets, string, sys
sys.path.insert(0, __file__.rsplit("solo_review.py", 1)[0])
import hub

gid = sys.argv[1]
pkg = hub.STANDALONE[gid]["package"]
code = "".join(secrets.choice(string.ascii_letters + string.digits) for _ in range(24))
print("code   :", code)
print('config : "review": "%s"' % hashlib.sha256((pkg + ":" + code).encode()).hexdigest())
