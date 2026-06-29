'''
 * Interseguro JOB
 * process_audio_batch
 * Job de procesamiento de audios
 *
 * @author Igorov
'''
from src.utils.logger import logger
from src.utils.environment import Environment
from src.services.service import Service
from src.integrations.gcs.gcs_client import GcsClient
from src.integrations.gemini.gemini_client import GeminiClient
from dotenv import load_dotenv

load_dotenv()

def init():   
    try:
        logger.info('=== Iniciando Job ===')

        # Obteniendo variables de entorno
        env = Environment()

        # Instanciando integraciones
        gcs = GcsClient()
        gemini = GeminiClient(api_key=env.get_gemini_api_key())

        # Instanciando el service con inyección de dependencias
        service = Service(env, gcs, gemini)

        
        service.execute()
    except Exception as error:
        logger.error(f'Error fatal en el job: {str(error)}')

if __name__ == '__main__':
    init()
