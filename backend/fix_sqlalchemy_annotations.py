#!/usr/bin/env python3
"""
Automated fix for SQLAlchemy 2.0 Mapped[] annotations.
Backs up files before modifying.
"""
import re
from pathlib import Path

FILES_TO_FIX = [
    "app/models/user.py",
    "app/models/customer.py", 
    "app/models/tenant.py",
    "app/models/product.py",
    "app/models/conversation.py",  # Already identified
    "app/models/branch.py",  # Double-check this one too
]

# Pattern: matches `field_name: List["Model"] = relationship(`
# Captures: field_name, Model, and the rest of the line
RELATIONSHIP_PATTERN = re.compile(
    r'(\w+):\s*List\[(["\']?\w+["\']?)\]\s*=\s*relationship\('
)

def fix_file(filepath: str):
    path = Path(filepath)
    if not path.exists():
        print(f"⚠️  Skipping {filepath} - file not found")
        return
    
    # Read content
    content = path.read_text()
    original = content
    
    # Backup first
    backup = path.with_suffix(path.suffix + ".bak")
    backup.write_text(content)
    print(f"✓ Backed up {filepath} → {backup}")
    
    # Step 1: Ensure Mapped is imported from sqlalchemy.orm
    if "from sqlalchemy.orm import" in content:
        # Add Mapped to existing import if not present
        if "Mapped" not in content.split("from sqlalchemy.orm import")[1].split("\n")[0]:
            content = content.replace(
                "from sqlalchemy.orm import",
                "from sqlalchemy.orm import Mapped, "
            )
            print(f"  → Added Mapped to imports")
    else:
        # Add new import line after Base import
        content = content.replace(
            "from app.core.database import Base",
            "from app.core.database import Base\nfrom sqlalchemy.orm import Mapped"
        )
        print(f"  → Added Mapped import")
    
    # Step 2: Wrap List[...] relationships with Mapped[...]
    def replace_func(match):
        field_name = match.group(1)
        model_ref = match.group(2)
        return f'{field_name}: Mapped[List[{model_ref}]] = relationship('
    
    content, count = RELATIONSHIP_PATTERN.subn(replace_func, content)
    if count > 0:
        print(f"  → Fixed {count} relationship annotation(s)")
    
    # Step 3: Write back if changed
    if content != original:
        path.write_text(content)
        print(f"✓ Updated {filepath}")
    else:
        print(f"○ No changes needed for {filepath}")

if __name__ == "__main__":
    print("🔧 Starting SQLAlchemy 2.0 annotation fix...\n")
    for f in FILES_TO_FIX:
        print(f"\n📄 Processing {f}:")
        fix_file(f)
    print("\n✅ Done! Review .bak files if you need to rollback.")
