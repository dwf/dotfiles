// Syntax-check the button-card JavaScript templates ([[[ ... ]]]) in a
// dashboard, given as JSON. Templates are compiled, not run, the way
// button-card compiles them, so this catches syntax errors (e.g. quoting
// mistakes from interpolating Nix values into JavaScript strings) but not
// errors that only happen at run time.
//
// Usage: node check-dashboard-templates.js DASHBOARD-NAME DASHBOARD.json
"use strict";

const fs = require("fs");

const [name, file] = process.argv.slice(2);
const dashboard = JSON.parse(fs.readFileSync(file, "utf8"));

// As button-card's _getTemplateOrValue: exactly three brackets on each side
// of the trimmed string make a template.
const templatePattern = /^(\[{3,})(.*?)(\]{3,})$/s;
// As button-card's _evalTemplate.
const params = ["states", "entity", "user", "hass", "variables", "html", "helpers"];

const failures = [];
let count = 0;

function pathTo(path, key) {
  return /^[A-Za-z_]\w*$/.test(key) ? `${path}.${key}` : `${path}[${JSON.stringify(key)}]`;
}

function check(value, path) {
  const match = value.trim().match(templatePattern);
  if (!match || match[1].length !== 3 || match[3].length !== 3) return;
  count++;
  try {
    new Function(...params, `'use strict'; ${match[2]}`);
  } catch (e) {
    const body = match[2].trim().split("\n").map((l) => `      ${l}`).join("\n");
    failures.push(`  ${path || "(top level)"}: ${e.message}\n${body}`);
  }
}

function walk(value, path) {
  if (typeof value === "string") check(value, path);
  else if (Array.isArray(value)) value.forEach((v, i) => walk(v, `${path}[${i}]`));
  else if (value && typeof value === "object")
    for (const [k, v] of Object.entries(value)) walk(v, pathTo(path, k));
}

walk(dashboard, "");

if (failures.length > 0) {
  console.error(
    `Dashboard "${name}": ${failures.length} of ${count} button-card templates ` +
      `don't compile:\n${failures.join("\n")}`,
  );
  process.exit(1);
}
console.log(`Dashboard "${name}": ${count} button-card templates compile.`);
