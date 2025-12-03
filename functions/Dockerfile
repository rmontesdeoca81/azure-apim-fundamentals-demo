# Dockerfile para Math API en AKS
# Convierte la Azure Function en container standalone

FROM python:3.11-slim

WORKDIR /app

# Copiar código de la función
COPY MathFunctions/__init__.py /app/main.py
COPY requirements.txt /app/

# Instalar dependencias
RUN pip install --no-cache-dir -r requirements.txt flask gunicorn

# Crear wrapper Flask para la función
COPY <<'EOF' /app/app.py
from flask import Flask, request, jsonify
import json
import logging
from datetime import datetime

app = Flask(__name__)
logging.basicConfig(level=logging.INFO)

@app.route('/api/add', methods=['GET', 'POST'])
def add():
    try:
        if request.method == 'POST':
            data = request.get_json()
            a = float(data.get('a', 0))
            b = float(data.get('b', 0))
        else:
            a = float(request.args.get('a', 0))
            b = float(request.args.get('b', 0))
        
        result = a + b
        
        response = {
            "operation": "addition",
            "input": {"a": a, "b": b},
            "result": result,
            "timestamp": datetime.utcnow().isoformat(),
            "backend": "aks",
            "message": f"La suma de {a} y {b} es {result}"
        }
        
        return jsonify(response), 200
    
    except Exception as e:
        return jsonify({
            "error": str(e),
            "timestamp": datetime.utcnow().isoformat()
        }), 400

@app.route('/health', methods=['GET'])
def health():
    return jsonify({"status": "healthy", "service": "math-api"}), 200

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8080)
EOF

EXPOSE 8080

# Ejecutar con gunicorn para producción
CMD ["gunicorn", "--bind", "0.0.0.0:8080", "--workers", "2", "--timeout", "60", "app:app"]
