#!/usr/bin/env python3
"""
ega_txt_viewer.py
Lee un archivo generado con los códigos hex EGA y lo reconstruye como imagen.
"""

import sys
from PIL import Image

# Paleta EGA en RGB (igual que en el otro script)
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

def read_ega_txt(path, width=38, height=38):
    """
    Lee el archivo .txt y devuelve una lista 2D con caracteres hex.
    """
    with open(path, "r", encoding="utf-8") as f:
        data = f.read()

    # quitar el '%' final
    if data.endswith("%"):
        data = data[:-1]

    lines = data.splitlines()

    # cada línea debe terminar con '@', lo removemos
    matrix = []
    for line in lines:
        if not line.endswith("@"):
            raise ValueError("Falta '@' al final de una fila")
        row = line[:-1]  # quitar '@'
        if len(row) != width:
            raise ValueError(f"Fila con longitud {len(row)}, esperado {width}")
        matrix.append(list(row))

    if len(matrix) != height:
        raise ValueError(f"Número de filas {len(matrix)}, esperado {height}")

    return matrix

def ega_txt_to_image(matrix, output="reconstruida.png"):
    height = len(matrix)
    width = len(matrix[0])
    im = Image.new("RGB", (width, height))
    pixels = im.load()

    for y in range(height):
        for x in range(width):
            hexchar = matrix[y][x].upper()
            if hexchar not in EGA_PALETTE:
                raise ValueError(f"Carácter inválido en ({x},{y}): {hexchar}")
            pixels[x,y] = EGA_PALETTE[hexchar]

    im.save(output)
    im.show()
    print(f"Imagen reconstruida guardada en {output}")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Uso: python ega_txt_viewer.py archivo.txt")
        sys.exit(1)

    path = sys.argv[1]
    try:
        matrix = read_ega_txt(path)
        ega_txt_to_image(matrix)
    except Exception as e:
        print("Error:", e)
        sys.exit(1)
