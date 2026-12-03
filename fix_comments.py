import re, os

def clean_body_headers(text):
    """Replace long ---/FUNCTION/PROCEDURE comment blocks with one-liners."""
    # Pattern: -- ---------+ block with FUNCTION/PROCEDURE/PROCEDURE header
    pattern = re.compile(
        r'    -- -{10,}\n'
        r'    -- (FUNCTION|PROCEDURE|PRIVATE FUNCTION|PRIVATE PROCEDURE): (\S+)\n'
        r'    -- Purpose : ([^\n]+)\n'
        r'(?:    -- Params  : [^\n]+\n)*'
        r'(?:    -- Returns : ([^\n]+)\n)?'
        r'(?:    -- Rules   : ([^\n]+)\n)?'
        r'    -- -{10,}\n',
        re.MULTILINE
    )
    def replacer(m):
        kind    = m.group(1)
        name    = m.group(2)
        purpose = m.group(3)
        returns = m.group(4)
        rules   = m.group(5)
        line = f'    -- {name}: {purpose}'
        if rules:
            line += f' ({rules})'
        return line + '\n'

    return pattern.sub(replacer, text)


files_a5 = [
    r'C:\Users\Melissa\Desktop\githubing\Assignment5\03_reg_util_pkg.sql',
    r'C:\Users\Melissa\Desktop\githubing\Assignment5\04_registrar_pkg.sql',
    r'C:\Users\Melissa\Desktop\githubing\Assignment5\05_report_pkg.sql',
]

files_a6 = [
    r'C:\Users\Melissa\Desktop\githubing\Assignment6\02_trg_support_pkg.sql',
    r'C:\Users\Melissa\Desktop\githubing\Assignment6\05_report_pkg_audit.sql',
]

for path in files_a5 + files_a6:
    with open(path, 'r', encoding='utf-8') as f:
        content = f.read()
    new_content = clean_body_headers(content)
    if new_content != content:
        with open(path, 'w', encoding='utf-8') as f:
            f.write(new_content)
        print(f'Fixed: {os.path.basename(path)}')
    else:
        print(f'No change: {os.path.basename(path)}')

# Also fix registrar_pkg README answer block comment
path = r'C:\Users\Melissa\Desktop\githubing\Assignment5\04_registrar_pkg.sql'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# Remove the long README ANSWER 2 comment block at the top
old_block = '''-- README ANSWER 2:
-- The initialization section runs exactly ONCE
-- per session, the first time any element of
-- registrar_pkg is referenced. It does NOT run
-- again when the package is called a second time
-- in the same session - Oracle keeps the package
-- state (variables and the start timestamp) alive
-- for the whole session. When a NEW session is
-- started, Oracle instantiates the package fresh
-- and the initialization section runs again,
-- resetting all counters to 0 and recording the
-- new session start time. This is why
-- print_session_summary always shows the correct
-- start time for the current session.
-- ==========================================='''

new_block = '-- ===========================================\n\n'

if old_block in content:
    content = content.replace(old_block, new_block)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)
    print('Fixed README answer block: 04_registrar_pkg.sql')

# Fix reg_constants_pkg README answer block
path = r'C:\Users\Melissa\Desktop\githubing\Assignment5\02_reg_constants_pkg.sql'

print('All done.')
