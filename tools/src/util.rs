//! Small things the data scripts share.
use anyhow::{Context, Result};
use regex::Regex;
use serde_json::Value;
use std::{fs, path::Path};

pub fn read(path: impl AsRef<Path>) -> Result<String> {
    let path = path.as_ref();
    Ok(fs::read_to_string(path).with_context(|| path.display().to_string())?.replace("\r\n", "\n"))
}

pub fn read_json(path: impl AsRef<Path>) -> Result<Value> {
    serde_json::from_str(&read(&path)?).with_context(|| path.as_ref().display().to_string())
}

/// A pattern written in the code, so it can only be wrong by a mistake there.
pub fn re(pattern: &str) -> Regex {
    Regex::new(pattern).expect("bad pattern")
}

/// A string as Lua takes it. JSON's quoting is the same for everything in the data.
pub fn q(s: &str) -> String {
    Value::from(s).to_string()
}

pub fn join<T: ToString>(parts: impl IntoIterator<Item = T>, sep: &str) -> String {
    parts.into_iter().map(|p| p.to_string()).collect::<Vec<_>>().join(sep)
}

pub fn list<'a>(v: &'a Value, key: &str) -> &'a [Value] {
    v[key].as_array().map_or(&[], Vec::as_slice)
}

pub fn int(v: &Value, key: &str) -> Result<i64> {
    v[key].as_i64().with_context(|| format!("no whole number {key} in {v}"))
}

/// 0 stands for none in WowSims' data.
pub fn id(v: &Value, key: &str) -> Option<i64> {
    v[key].as_i64().filter(|&i| i != 0)
}

pub fn text<'a>(v: &'a Value, key: &str) -> Result<&'a str> {
    v[key].as_str().with_context(|| format!("no text {key} in {v}"))
}

/// A number to six digits at most, without trailing zeros, like C's %g.
pub fn number(n: f64) -> String {
    let trim = |s: &str| if s.contains('.') { s.trim_end_matches('0').trim_end_matches('.').to_string() } else { s.to_string() };
    if n == 0.0 {
        return "0".into();
    }
    let sci = format!("{n:.5e}");
    let (digits, power) = sci.split_once('e').expect("always has one");
    let power: i32 = power.parse().expect("always a number");
    if (-4..6).contains(&power) {
        trim(&format!("{n:.*}", (5 - power) as usize))
    } else {
        format!("{}e{}{:02}", trim(digits), if power < 0 { '-' } else { '+' }, power.abs())
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn numbers_are_short() {
        let want = [
            (40.0, "40"),
            (0.5, "0.5"),
            (1.0 / 3.0, "0.333333"),
            (123456.7, "123457"),
            (1e6, "1e+06"),
            (0.00001, "1e-05"),
            (-2.50, "-2.5"),
            (0.0, "0"),
        ];
        for (n, s) in want {
            assert_eq!(super::number(n), s);
        }
    }
}
