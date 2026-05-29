#!/usr/bin/env python3
"""
Extended fix for ALL SQLAlchemy 2.0 relationship annotations.
Handles both List[Model] and single Model relationships.
"""
import re
from pathlib import Path

# Get all model files
MODEL_DIR = Path("app/models")
FILES = list(MODEL_DIR.glob("*.py"))

# Pattern 1: List[Model] = relationship(
LIST_PATTERN = re.compile(
    r'(\w+):\s*List\[(["\']?\w+["\']?)\]\s*=\s*relationship\('
)

# Pattern 2: Single "Model" = relationship( (not List, not Mapped already)
SINGLE_PATTERN = re.compile(
    r'(\w+):\s*(["\']?\w+["\']?)\s*=\s*relationship\('
)

def fix_file(filepath: Path):
    content = filepath.read_text()
    original = content
    
    # Skip if already has __allow_unmapped__ (opt-out)
    if "__allow_unmapped__ = True" in content:
        print(f"○ Skipping {filepath} (has __allow_unmapped__)")
        return
    
    # Backup
    backup = filepath.with_suffix(filepath.suffix + ".bak2")
    backup.write_text(content)
    
    # Ensure Mapped import
    if "from sqlalchemy.orm import" in content:
        import_line = content.split("from sqlalchemy.orm import")[1].split("\n")[0]
        if "Mapped" not in import_line and "Mapped," not in import_line:
            content = content.replace(
                "from sqlalchemy.orm import",
                "from sqlalchemy.orm import Mapped, "
            )
    
    # Fix List[Model] relationships
    def list_replace(m):
        field, model = m.group(1), m.group(2)
        return f'{field}: Mapped[List[{model}]] = relationship('
    
    content, list_count = LIST_PATTERN.subn(list_replace, content)
    
    # Fix single Model relationships (exclude already-wrapped, ClassVar, etc.)
    def single_replace(m):
        field, model = m.group(1), m.group(2)
        # Skip if already Mapped, or looks like a non-relationship type
        if field in ['id', 'created_at', 'updated_at', 'tenant_id']:
            return m.group(0)  # Skip common non-relationship fields
        return f'{field}: Mapped[{model}] = relationship('
    
    # Only apply to lines containing "relationship("
    lines = content.split('\n')
    new_lines = []
    single_count = 0
    for line in lines:
        if '= relationship(' in line and 'Mapped[' not in line and 'List[' not in line:
            # Try to match and replace
            match = SINGLE_PATTERN.search(line)
            if match and match.group(1) not in ['id', 'created_at', 'updated_at']:
                line = SINGLE_PATTERN.sub(single_replace, line)
                single_count += 1
        new_lines.append(line)
    
    content = '\n'.join(new_lines)
    
    # Write back if changed
    if content != original:
        filepath.write_text(content)
        print(f"✓ {filepath.name}: +{list_count} List, +{single_count} single relationships fixed")
    else:
        print(f"○ {filepath.name}: no changes")

if __name__ == "__main__":
    print("🔧 Fixing ALL SQLAlchemy 2.0 relationship annotations...\n")
    for f in sorted(FILES):
        if f.name.startswith('_') or f.name.endswith('.bak'):
            continue
        print(f"📄 {f.name}:")
        fix_file(f)
    print("\n✅ Done! Check .bak2 files to rollback if needed.")
