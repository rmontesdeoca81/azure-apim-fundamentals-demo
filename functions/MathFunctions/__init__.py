import azure.functions as func
import json
import logging
from datetime import datetime

def main(req: func.HttpRequest) -> func.HttpResponse:
    """
    Azure Function que realiza suma de dos números.
    Acepta parámetros por query string (?a=5&b=3) o JSON body.
    """
    logging.info('MathFunctions: Processing addition request')
    
    try:
        # Intentar obtener parámetros de query string
        a = req.params.get('a')
        b = req.params.get('b')
        
        # Si no están en query string, intentar obtener del body JSON
        if not a or not b:
            try:
                req_body = req.get_json()
                a = req_body.get('a')
                b = req_body.get('b')
            except ValueError:
                pass
        
        # Validar que se recibieron ambos parámetros
        if a is None or b is None:
            return func.HttpResponse(
                json.dumps({
                    "error": "Missing parameters",
                    "message": "Please provide both 'a' and 'b' parameters",
                    "usage": {
                        "query_string": "?a=5&b=3",
                        "json_body": '{"a": 5, "b": 3}'
                    }
                }),
                status_code=400,
                mimetype="application/json"
            )
        
        # Convertir a números y realizar suma
        try:
            num_a = float(a)
            num_b = float(b)
            result = num_a + num_b
            
            # Preparar respuesta
            response_data = {
                "operation": "addition",
                "input": {
                    "a": num_a,
                    "b": num_b
                },
                "result": result,
                "timestamp": datetime.utcnow().isoformat() + "Z",
                "function": "MathFunctions/add"
            }
            
            logging.info(f'Successfully calculated: {num_a} + {num_b} = {result}')
            
            return func.HttpResponse(
                json.dumps(response_data),
                status_code=200,
                mimetype="application/json"
            )
            
        except (ValueError, TypeError) as e:
            return func.HttpResponse(
                json.dumps({
                    "error": "Invalid parameters",
                    "message": f"Parameters must be numeric values: {str(e)}"
                }),
                status_code=400,
                mimetype="application/json"
            )
    
    except Exception as e:
        logging.error(f'Error processing request: {str(e)}')
        return func.HttpResponse(
            json.dumps({
                "error": "Internal server error",
                "message": str(e)
            }),
            status_code=500,
            mimetype="application/json"
        )
