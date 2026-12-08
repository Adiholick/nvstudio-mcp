export interface ValidationResult {
    valid: boolean;
    error?: string;
    line?: number;
}

/**
 * Heuristic pre-commit syntax validator for Luau.
 * Validates bracket parity, string literals (including Luau backtick interpolated strings
 * and multiline [[ ]] strings), multiline comments, and block keywords
 * (function, do, statement if ... then across lines, repeat ... until, end),
 * while ignoring property/method names after '.' or ':'.
 */
export function validateLuauSyntax(source: string): ValidationResult {
    const lines = source.split('\n');
    let parenDepth = 0;   // ()
    let braceDepth = 0;   // {}
    let bracketDepth = 0; // []
    let blockDepth = 0;   // function, do, statement if ... then -> end
    let repeatDepth = 0;  // repeat -> until

    let inString = false;
    let stringChar = '';
    let inMultilineString = false;
    let multilineEqCount = 0;
    let inMultilineComment = false;

    // Stack untuk melacak string interpolasi backtick (`...{expr}...`)
    // Setiap entri mencatat kedalaman brace saat `{` interpolasi dibuka.
    let inBacktick = false;
    const interpBraceStack: number[] = [];

    // Melacak `if` statement vs `if` expression / `elseif` melintasi beberapa baris
    const pendingIfStack: Array<'stmt' | 'expr' | 'elseif-stmt' | 'elseif-expr'> = [];
    const exprIfStack: Array<'expr'> = [];
    let lastThenWasExpr = false;
    let lastElseWasExpr = false;
    let prevToken: string | null = null;

    const EXPR_IF_PRECEDERS = new Set([
        '=', 'return', '(', ',', '{', '[', 'and', 'or', 'not', '#',
        '+', '-', '*', '/', '//', '%', '^', '..', '==', '~=', '<', '>', '<=', '>=', '::',
        '+=', '-=', '*=', '/=', '%=', '^=', '..=',
    ]);

    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        let j = 0;
        const lineTokens: string[] = [];

        let stringContinued = false;

        while (j < line.length) {
            const char = line[j];
            const nextChar = line[j + 1] || '';

            // 1. Inside multiline comment
            if (inMultilineComment) {
                if (char === ']') {
                    let k = j + 1;
                    let eq = 0;
                    while (line[k] === '=') { eq++; k++; }
                    if (line[k] === ']' && eq === multilineEqCount) {
                        inMultilineComment = false;
                        j = k + 1;
                        continue;
                    }
                }
                j++;
                continue;
            }

            // 2. Inside standard single/double-quoted string
            if (inString) {
                if (char === '\\') {
                    if (j === line.length - 1 || (j === line.length - 2 && line[j + 1] === '\r')) {
                        stringContinued = true;
                        break;
                    }
                    j += 2;
                    continue;
                }
                if (char === stringChar) {
                    inString = false;
                    lineTokens.push('<lit>');
                }
                j++;
                continue;
            }

            // 3. Inside multiline [[ ]] string
            if (inMultilineString) {
                if (char === ']') {
                    let k = j + 1;
                    let eq = 0;
                    while (line[k] === '=') { eq++; k++; }
                    if (line[k] === ']' && eq === multilineEqCount) {
                        inMultilineString = false;
                        lineTokens.push('<lit>');
                        j = k + 1;
                        continue;
                    }
                }
                j++;
                continue;
            }

            // 4. Inside Luau backtick interpolated string (`...{expr}...`)
            if (inBacktick) {
                if (char === '\\') {
                    j += 2;
                    continue;
                }
                if (char === '`') {
                    inBacktick = false;
                    lineTokens.push('<lit>');
                    j++;
                    continue;
                }
                if (char === '{') {
                    // Masuk ke ekspresi Luau di dalam interpolasi
                    inBacktick = false;
                    braceDepth++;
                    interpBraceStack.push(braceDepth);
                    lineTokens.push('{');
                    j++;
                    continue;
                }
                j++;
                continue;
            }

            // 5. Comments: --[[ ... ]] or -- ...
            if (char === '-' && nextChar === '-') {
                const nextNextChar = line[j + 2] || '';
                if (nextNextChar === '[') {
                    let k = j + 3;
                    let eq = 0;
                    while (line[k] === '=') { eq++; k++; }
                    if (line[k] === '[') {
                        inMultilineComment = true;
                        multilineEqCount = eq;
                        j = k + 1;
                        continue;
                    }
                }
                break; // Single-line comment
            }

            // 6. String literal starts
            if (char === '"' || char === "'") {
                inString = true;
                stringChar = char;
                j++;
                continue;
            }
            if (char === '`') {
                inBacktick = true;
                j++;
                continue;
            }
            if (char === '[') {
                let k = j + 1;
                let eq = 0;
                while (line[k] === '=') { eq++; k++; }
                if (line[k] === '[') {
                    inMultilineString = true;
                    multilineEqCount = eq;
                    j = k + 1;
                    continue;
                }
            }

            // 7. Brackets & operators & identifiers
            if (char === '(') {
                parenDepth++;
                lineTokens.push('(');
            } else if (char === ')') {
                parenDepth--;
                lineTokens.push(')');
                if (parenDepth < 0) return { valid: false, error: 'Kelebihan tutup kurung ")"', line: i + 1 };
            } else if (char === '{') {
                braceDepth++;
                lineTokens.push('{');
            } else if (char === '}') {
                if (interpBraceStack.length > 0 && interpBraceStack[interpBraceStack.length - 1] === braceDepth) {
                    // Kembali ke string interpolasi backtick
                    interpBraceStack.pop();
                    braceDepth--;
                    lineTokens.push('}');
                    inBacktick = true;
                    j++;
                    continue;
                }
                braceDepth--;
                lineTokens.push('}');
                if (braceDepth < 0) return { valid: false, error: 'Kelebihan tutup kurawal "}"', line: i + 1 };
            } else if (char === '[') {
                bracketDepth++;
                lineTokens.push('[');
            } else if (char === ']') {
                bracketDepth--;
                lineTokens.push(']');
                if (bracketDepth < 0) return { valid: false, error: 'Kelebihan tutup siku "]"', line: i + 1 };
            } else if (char === '.' && nextChar === '.') {
                if (line[j + 2] === '=') {
                    lineTokens.push('..=');
                    j += 3;
                } else {
                    lineTokens.push('..');
                    j += 2;
                }
                continue;
            } else if (char === ':' && nextChar === ':') {
                lineTokens.push('::');
                j += 2;
                continue;
            } else if (char === '/' && nextChar === '/') {
                lineTokens.push('//');
                j += 2;
                continue;
            } else if (char === '.' || char === ':') {
                lineTokens.push(char);
            } else if (('=~<>+-*/%^'.includes(char)) && nextChar === '=') {
                lineTokens.push(char + '=');
                j += 2;
                continue;
            } else if ('=,+*/%^<>-#'.includes(char)) {
                lineTokens.push(char);
            } else if (/[0-9]/.test(char)) {
                while (j < line.length && /[0-9a-fA-FxXoObB._eE]/.test(line[j])) {
                    j++;
                }
                lineTokens.push('<lit>');
                continue;
            } else if (/[a-zA-Z_]/.test(char)) {
                const start = j;
                while (j < line.length && /[a-zA-Z0-9_]/.test(line[j])) {
                    j++;
                }
                lineTokens.push(line.substring(start, j));
                continue;
            }

            j++;
        }

        if (inString && !stringContinued) {
            return { valid: false, error: 'String tidak ditutup (unclosed string literal)', line: i + 1 };
        }

        // Process tokens across lines for block balance
        for (let t = 0; t < lineTokens.length; t++) {
            const tok = lineTokens[t];
            const isMemberAccess = prevToken === '.' || prevToken === ':';

            if (!isMemberAccess) {
                if (tok === 'function') {
                    blockDepth++;
                } else if (tok === 'do') {
                    blockDepth++;
                } else if (tok === 'if') {
                    const isExpr =
                        (prevToken !== null && EXPR_IF_PRECEDERS.has(prevToken)) ||
                        (prevToken === 'then' && lastThenWasExpr) ||
                        (prevToken === 'else' && lastElseWasExpr);
                    pendingIfStack.push(isExpr ? 'expr' : 'stmt');
                } else if (tok === 'elseif') {
                    pendingIfStack.push(exprIfStack.length > 0 ? 'elseif-expr' : 'elseif-stmt');
                } else if (tok === 'then') {
                    const kind = pendingIfStack.pop();
                    if (kind === 'stmt') {
                        blockDepth++;
                        lastThenWasExpr = false;
                    } else if (kind === 'expr') {
                        exprIfStack.push('expr');
                        lastThenWasExpr = true;
                    } else if (kind === 'elseif-expr') {
                        lastThenWasExpr = true;
                    } else {
                        lastThenWasExpr = false;
                    }
                } else if (tok === 'else') {
                    if (exprIfStack.length > 0) {
                        exprIfStack.pop();
                        lastElseWasExpr = true;
                    } else {
                        lastElseWasExpr = false;
                    }
                } else if (tok === 'repeat') {
                    repeatDepth++;
                } else if (tok === 'until') {
                    repeatDepth--;
                    if (repeatDepth < 0) return { valid: false, error: 'Kelebihan kata kunci "until"', line: i + 1 };
                } else if (tok === 'end') {
                    blockDepth--;
                    if (blockDepth < 0) return { valid: false, error: 'Kelebihan kata kunci "end"', line: i + 1 };
                }
            }

            prevToken = tok;
        }
    }

    if (inString) return { valid: false, error: 'String tidak ditutup (unclosed string literal)' };

    if (inBacktick) return { valid: false, error: 'Interpolated string backtick tidak ditutup (unclosed `)' };
    if (inMultilineString) return { valid: false, error: 'Multiline string tidak ditutup (unclosed [[ ]])' };
    if (inMultilineComment) return { valid: false, error: 'Multiline comment tidak ditutup (unclosed --[[ ]])' };

    if (parenDepth > 0) return { valid: false, error: 'Kekurangan tutup kurung ")"' };
    if (braceDepth > 0) return { valid: false, error: 'Kekurangan tutup kurawal "}"' };
    if (bracketDepth > 0) return { valid: false, error: 'Kekurangan tutup siku "]"' };

    if (repeatDepth > 0) return { valid: false, error: 'Kekurangan kata kunci "until"' };
    if (blockDepth > 0) return { valid: false, error: 'Kekurangan kata kunci "end" (blok tidak ditutup)' };

    return { valid: true };
}
