#!/usr/bin/env python3
"""
image_to_ega_txt_mejorado.py
Convierte una imagen a formato EGA con mejor conversión de color usando dithering.
"""

import sys
from PIL import Image
import math

# Paleta EGA (valores RGB aproximados)
EGA_PALETTE = {
    '0': (0, 0, 0),           # Negro
    '1': (0, 0, 170),         # Azul
    '2': (0, 170, 0),         # Verde
    '3': (0, 170, 170),       # Cyan
    '4': (170, 0, 0),         # Rojo
    '5': (170, 0, 170),       # Magenta
    '6': (170, 85, 0),        # Marrón
    '7': (170, 170, 170),     # Blanco (gris claro)
    '8': (85, 85, 85),        # Gris oscuro
    '9': (85, 85, 255),       # Azul claro
    'A': (85, 255, 85),       # Verde claro
    'B': (85, 255, 255),      # Cyan claro
    'C': (255, 85, 85),       # Rojo claro
    'D': (255, 85, 255),      # Magenta claro
    'E': (255, 255, 85),      # Amarillo
    'F': (255, 255, 255),     # Blanco brillante
}

PALETTE_ITEMS = list(EGA_PALETTE.items())

def rgb_to_lab(r, g, b):
    """Convierte RGB a LAB (espacio de color perceptual)"""
    # Normalizar RGB
    r, g, b = r / 255.0, g / 255.0, b / 255.0
    
    # Convertir a XYZ
    def pivot_rgb(n):
        return ((n + 0.055) / 1.055) ** 2.4 if n > 0.04045 else n / 12.92
    
    r, g, b = pivot_rgb(r), pivot_rgb(g), pivot_rgb(b)
    
    x = r * 0.4124 + g * 0.3576 + b * 0.1805
    y = r * 0.2126 + g * 0.7152 + b * 0.0722
    z = r * 0.0193 + g * 0.1192 + b * 0.9505
    
    # Convertir XYZ a LAB
    def pivot_xyz(n):
        return n ** (1/3) if n > 0.008856 else (7.787 * n) + (16/116)
    
    x, y, z = pivot_xyz(x / 0.95047), pivot_xyz(y / 1.00000), pivot_xyz(z / 1.08883)
    
    l = max(0, (116 * y) - 16)
    a = 500 * (x - y)
    b = 200 * (y - z)
    
    return l, a, b

def color_distance_lab(rgb1, rgb2):
    """Calcula distancia perceptual entre dos colores RGB"""
    l1, a1, b1 = rgb_to_lab(*rgb1)
    l2, a2, b2 = rgb_to_lab(*rgb2)
    return math.sqrt((l1-l2)**2 + (a1-a2)**2 + (b1-b2)**2)

def nearest_ega_color_hex(r, g, b):
    """Encuentra el color EGA más cercano usando distancia perceptual"""
    best = None
    best_dist = float('inf')
    
    for hexchar, ega_rgb in PALETTE_ITEMS:
        dist = color_distance_lab((r, g, b), ega_rgb)
        if dist < best_dist:
            best_dist = dist
            best = hexchar
    
    return best, EGA_PALETTE[best]

def floyd_steinberg_dithering(im, target_w=416, target_h=304):
    """Aplica dithering Floyd-Steinberg para mejor conversión"""
    # Trabajar con una copia en float para acumular errores
    pixels = im.load()
    width, height = im.size
    
    # Crear matriz de error
    error_r = [[0.0] * width for _ in range(height)]
    error_g = [[0.0] * width for _ in range(height)]
    error_b = [[0.0] * width for _ in range(height)]
    
    result = []
    
    for y in range(height):
        row_chars = []
        for x in range(width):
            # Obtener pixel con error acumulado
            old_r, old_g, old_b = pixels[x, y]
            r = max(0, min(255, old_r + error_r[y][x]))
            g = max(0, min(255, old_g + error_g[y][x]))
            b = max(0, min(255, old_b + error_b[y][x]))
            
            # Encontrar color EGA más cercano
            hexchar, (new_r, new_g, new_b) = nearest_ega_color_hex(int(r), int(g), int(b))
            row_chars.append(hexchar)
            
            # Calcular error
            err_r = r - new_r
            err_g = g - new_g
            err_b = b - new_b
            
            # Distribuir error (Floyd-Steinberg)
            if x + 1 < width:
                error_r[y][x + 1] += err_r * 7/16
                error_g[y][x + 1] += err_g * 7/16
                error_b[y][x + 1] += err_b * 7/16
            
            if y + 1 < height:
                if x > 0:
                    error_r[y + 1][x - 1] += err_r * 3/16
                    error_g[y + 1][x - 1] += err_g * 3/16
                    error_b[y + 1][x - 1] += err_b * 3/16
                
                error_r[y + 1][x] += err_r * 5/16
                error_g[y + 1][x] += err_g * 5/16
                error_b[y + 1][x] += err_b * 5/16
                
                if x + 1 < width:
                    error_r[y + 1][x + 1] += err_r * 1/16
                    error_g[y + 1][x + 1] += err_g * 1/16
                    error_b[y + 1][x + 1] += err_b * 1/16
        
        result.append(''.join(row_chars))
    
    return result

def convert_image_to_ega_txt(input_path, output_path, target_w=416, target_h=304, 
                             use_dithering=True, resample=Image.LANCZOS):
    # Abrir y redimensionar imagen
    im = Image.open(input_path).convert('RGB')
    if im.size != (target_w, target_h):
        im = im.resize((target_w, target_h), resample=resample)
    
    if use_dithering:
        rows = floyd_steinberg_dithering(im, target_w, target_h)
    else:
        # Método simple sin dithering
        pixels = im.load()
        rows = []
        for y in range(target_h):
            row_chars = []
            for x in range(target_w):
                r, g, b = pixels[x, y]
                hexchar, _ = nearest_ega_color_hex(r, g, b)
                row_chars.append(hexchar)
            rows.append(''.join(row_chars))
    
    # Escribir archivo
    with open(output_path, 'w', encoding='utf-8') as f:
        for i, row in enumerate(rows):
            if i < len(rows) - 1:
                f.write(row + '@\n')
            else:
                f.write(row + '@%')
    
    print(f"Conversión completa: {input_path} -> {output_path}")
    print(f"Dimensiones: {target_w}x{target_h}")
    print(f"Dithering: {'Activado' if use_dithering else 'Desactivado'}")

if __name__ == '__main__':
    if len(sys.argv) < 3:
        print("Uso: python image_to_ega_txt_mejorado.py input_image output_txt [--no-dither]")
        sys.exit(1)
    
    in_path = sys.argv[1]
    out_path = sys.argv[2]
    use_dither = '--no-dither' not in sys.argv
    
    try:
        convert_image_to_ega_txt(in_path, out_path, use_dithering=use_dither)
    except Exception as e:
        print("Error:", e)
        sys.exit(1)