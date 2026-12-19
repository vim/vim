// Issue #20069 (JavaScript syntax highlighting not working properly with regex
//   patterns containing quotation marks)

const containsSymbols = password.match(/[!".../g);

// Regex literal inside a template literal substitution
const quoted = `'${value.replace(/'/g, "''")}'`;
const after = 'not part of a template literal';
