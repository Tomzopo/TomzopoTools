//! Draws the export icon, an arrow leaving a tray, as the white TGA the addon tints. The game has none.
use anyhow::Result;
use flate2::{Compression, Crc, write::ZlibEncoder};
use std::{fs, io::Write, path::Path};

const SIZE: usize = 64;
const SUB: usize = 4;

fn inside(x: f64, y: f64) -> bool {
    let within = |x0: f64, y0: f64, x1: f64, y1: f64| (x0..=x1).contains(&x) && (y0..=y1).contains(&y);
    let tray = within(9., 34., 16., 56.) || within(48., 34., 55., 56.) || within(9., 49., 55., 56.);
    let head = (6. ..=24.).contains(&y) && (x - 32.).abs() <= (y - 6.) * 0.85;
    tray || head || within(28.5, 22., 35.5, 42.)
}

fn alpha(px: usize, py: usize) -> u8 {
    let at = |p: usize, i: usize| p as f64 + (i as f64 + 0.5) / SUB as f64;
    let hits = (0..SUB * SUB).filter(|n| inside(at(px, n / SUB), at(py, n % SUB))).count();
    (255.0 * hits as f64 / (SUB * SUB) as f64).round() as u8
}

pub fn run(out: &Path, preview: Option<&Path>) -> Result<()> {
    let rows: Vec<Vec<u8>> = (0..SIZE).map(|y| (0..SIZE).map(|x| alpha(x, y)).collect()).collect();

    // uncompressed, 32 bit, bottom row first
    let mut tga = vec![0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, SIZE as u8, 0, SIZE as u8, 0, 32, 8];
    for a in rows.iter().rev().flatten() {
        tga.extend([255, 255, 255, *a]);
    }
    fs::write(out, tga)?;

    if let Some(preview) = preview {
        // on dark, as it looks in game
        let mut grey = ZlibEncoder::new(Vec::new(), Compression::default());
        for row in &rows {
            grey.write_all(&[0])?;
            grey.write_all(&row.iter().map(|&a| (30 + a as u32 * 200 / 255) as u8).collect::<Vec<_>>())?;
        }
        let mut header = [(SIZE as u32).to_be_bytes(), (SIZE as u32).to_be_bytes()].concat();
        header.extend([8, 0, 0, 0, 0]);
        let mut png = b"\x89PNG\r\n\x1a\n".to_vec();
        for (kind, data) in [(b"IHDR", header), (b"IDAT", grey.finish()?), (b"IEND", vec![])] {
            let mut crc = Crc::new();
            crc.update(kind);
            crc.update(&data);
            png.extend((data.len() as u32).to_be_bytes());
            png.extend(kind);
            png.extend(data);
            png.extend(crc.sum().to_be_bytes());
        }
        fs::write(preview, png)?;
    }
    Ok(())
}
