"""
Complete IT Support Chatbot Backend
- Flutter App Integration
- Twilio Voice Call Integration
- Ollama LLM Backend

Run it: python app.py
ngrok http 5000
"""
from flask import Flask, request, jsonify
from flask_cors import CORS
from twilio.twiml.voice_response import VoiceResponse, Gather, Say
from chatbot import SmartChatbot
import os
import logging
from datetime import datetime

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Initialize Flask
app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter

# Initialize chatbot
logger.info("🤖 Initializing chatbot...")
bot = SmartChatbot(kb_path="./knowledge_base_ollama.pkl")
logger.info("✅ Chatbot ready!")

# Store voice call transcriptions temporarily (in production, use Redis)
voice_transcriptions = {}

# ============================================================================
# HEALTH CHECK
# ============================================================================

@app.route('/health', methods=['GET'])
@app.route('/api/health', methods=['GET'])
def health_check():
    """Health check endpoint for Flutter"""
    return jsonify({
        "status": "healthy",
        "service": "IT Support Chatbot",
        "version": "1.0.0",
        "backend": "ollama",
        "timestamp": datetime.now().isoformat()
    }), 200


# ============================================================================
# FLUTTER CHAT ENDPOINTS
# ============================================================================

@app.route('/api/chat', methods=['POST'])
def chat():
    """
    Main chat endpoint for Flutter app
    
    Expected request body:
    {
        "message": "My monitor isn't working",
        "user": {
            "uid": "firebase_user_id",
            "tnumber": "T123456",
            "firstName": "John",
            "lastName": "Doe",
            "email": "john@example.com",
            "phone": "+1234567890",
            "department": "IT",
            "location": "New York"
        }
    }
    
    Response:
    {
        "response": "Bot response text",
        "ticket_id": "INC123456" (if ticket created),
        "confidence": 0.85,
        "session_info": {
            "category": "hardware",
            "conversation_length": 3,
            "attempted_solutions": 1
        },
        "timestamp": "2024-01-15T10:30:00"
    }
    """
    try:
        data = request.json
        
        # Validate request
        if not data or 'message' not in data:
            return jsonify({
                "error": "Missing required field: 'message'"
            }), 400
        
        message = data['message'].strip()
        user_data = data.get('user', {})
        
        if not message:
            return jsonify({
                "error": "Message cannot be empty"
            }), 400
        
        # Extract user identifier (use uid or tnumber)
        user_id = user_data.get('uid') or user_data.get('tnumber', 'anonymous')
        user_name = user_data.get('firstName', 'User')
        
        logger.info(f"📱 Flutter Chat - User: {user_id} ({user_name}), Message: {message[:50]}...")
        
        # Add user context to session (for better responses)
        session_id = f"flutter_{user_id}"
        
        # Get response from chatbot
        bot_response = bot.chat(message, session_id=session_id)
        
        # Get session info
        session = bot._get_session(session_id)
        
        # Extract ticket ID if created (check if response contains "Ticket INC")
        ticket_id = None
        if "Ticket INC" in bot_response or "✅ Ticket" in bot_response:
            # Extract ticket ID from response
            import re
            match = re.search(r'INC\d+', bot_response)
            if match:
                ticket_id = match.group(0)
        
        # Build response
        response_data = {
            "response": bot_response,
            "ticket_id": ticket_id,
            "confidence": 0.85,  # You can calculate this based on search results
            "session_info": {
                "category": session.get("category"),
                "conversation_length": len(session["history"]),
                "attempted_solutions": len(session["attempted_solutions"])
            },
            "timestamp": datetime.now().isoformat()
        }
        
        logger.info(f"✅ Response sent to Flutter user {user_id}")
        
        return jsonify(response_data), 200
        
    except Exception as e:
        logger.error(f"❌ Error in /api/chat: {e}", exc_info=True)
        return jsonify({
            "error": "Internal server error",
            "message": str(e)
        }), 500


@app.route('/api/chat/reset', methods=['POST'])
def reset_chat():
    """
    Reset conversation for a user
    
    Request: {"user_id": "firebase_uid_or_tnumber"}
    Response: {"message": "Conversation reset successfully", "user_id": "..."}
    """
    try:
        data = request.json
        
        if not data or 'user_id' not in data:
            return jsonify({
                "error": "Missing required field: 'user_id'"
            }), 400
        
        user_id = data['user_id']
        session_id = f"flutter_{user_id}"
        bot.reset_session(session_id)
        
        logger.info(f"🔄 Session reset for user: {user_id}")
        
        return jsonify({
            "message": "Conversation reset successfully",
            "user_id": user_id,
            "timestamp": datetime.now().isoformat()
        }), 200
        
    except Exception as e:
        logger.error(f"❌ Error in /api/chat/reset: {e}", exc_info=True)
        return jsonify({
            "error": "Internal server error",
            "message": str(e)
        }), 500


# ============================================================================
# TWILIO VOICE CALL ENDPOINTS (IMPROVED)
# ============================================================================

@app.route('/voice/incoming', methods=['POST'])
def voice_incoming():
    """
    Handle incoming Twilio voice calls
    Using Gather with speech recognition (more reliable than record + transcribe)
    """
    try:
        response = VoiceResponse()
        
        # Get caller info
        caller = request.form.get('From', 'unknown')
        call_sid = request.form.get('CallSid', 'unknown')
        
        logger.info(f"📞 Incoming call from: {caller} (SID: {call_sid})")
        
        # Use Gather with speech recognition (better than record)
        gather = Gather(
            input='speech',
            action='/voice/process_speech',
            speech_timeout='auto',
            language='en-US',
            hints='monitor, computer, printer, email, password, network, broken, not working',
        )
        
        gather.say(
            "Hello! Welcome to B H E I T Support. "
            "Please describe your technical issue in a few words.",
            voice='Polly.Joanna',
            language='en-US'
        )
        
        response.append(gather)
        
        # Fallback if no speech detected
        response.say(
            "I didn't hear anything. Please call back and describe your issue.",
            voice='Polly.Joanna'
        )
        response.hangup()
        
        return str(response), 200, {'Content-Type': 'text/xml'}
        
    except Exception as e:
        logger.error(f"❌ Error in /voice/incoming: {e}", exc_info=True)
        response = VoiceResponse()
        response.say(
            "Sorry, we're experiencing technical difficulties. Please try again later.",
            voice='Polly.Joanna'
        )
        return str(response), 200, {'Content-Type': 'text/xml'}


@app.route('/voice/process_speech', methods=['POST'])
def voice_process_speech():
    """
    Process speech input from Gather
    This receives the transcribed speech immediately
    """
    try:
        caller = request.form.get('From', 'unknown')
        call_sid = request.form.get('CallSid', 'unknown')
        speech_result = request.form.get('SpeechResult', '').strip()
        confidence = request.form.get('Confidence', '0.0')
        
        logger.info(f"🎤 Speech from {caller}: '{speech_result}' (confidence: {confidence})")
        
        response = VoiceResponse()
        
        if not speech_result:
            response.say(
                "I didn't catch that. Let me connect you with a support specialist.",
                voice='Polly.Joanna'
            )
            response.hangup()
            return str(response), 200, {'Content-Type': 'text/xml'}
        
        # Tell user we're processing
        response.say(
            "Got it. Let me check that for you.",
            voice='Polly.Joanna'
        )
        response.pause(length=1)
        
        # Process through chatbot
        session_id = f"voice_{caller}"
        
        try:
            bot_response = bot.chat(speech_result, session_id=session_id)
            logger.info(f"🤖 Bot response for {caller}: {bot_response[:200]}...")
            
            # AGGRESSIVE CLEANING for TTS
            clean_response = bot_response
            
            # Remove all emojis and special characters
            clean_response = clean_response.encode('ascii', 'ignore').decode('ascii')
            
            # Remove markdown and formatting
            clean_response = clean_response.replace('*', '').replace('_', '').replace('#', '')
            clean_response = clean_response.replace('Bot:', '').replace('Assistant:', '').strip()
            
            # Remove ticket formatting - speak it naturally
            import re
            clean_response = re.sub(r'✅ Ticket (INC\d+)', r'I have created ticket number \1', clean_response)
            clean_response = re.sub(r'Ticket (INC\d+)', r'ticket number \1', clean_response)
            clean_response = re.sub(r'INC(\d+)', r'I N C \1', clean_response)  # Spell out INC
            
            # Remove multiple newlines
            clean_response = ' '.join(clean_response.split())
            
            # If response contains ticket creation, simplify it
            if 'ticket' in clean_response.lower() or 'inc' in clean_response.lower():
                # Extract just the essential info
                ticket_match = re.search(r'I N C (\d+)', clean_response)
                if ticket_match:
                    ticket_num = ticket_match.group(1)
                    clean_response = (
                        f"I've created a support ticket, number I N C {ticket_num}, "
                        f"for your issue. A technician will contact you within 2 to 4 hours. "
                        f"Is there anything else I can help you with?"
                    )
                else:
                    clean_response = (
                        "I've created a support ticket for your issue. "
                        "A technician will contact you soon. "
                        "Is there anything else I can help you with?"
                    )
            else:
                # For regular responses, take only the first sentence or two
                sentences = clean_response.split('.')
                if len(sentences) > 2:
                    clean_response = '. '.join(sentences[:2]) + '.'
            
            # Absolute length limit for TTS
            if len(clean_response) > 400:
                clean_response = clean_response[:400] + "... Please check your email for full details."
            
            logger.info(f"🔊 Speaking to caller: {clean_response}")
            
            # Speak the response
            response.say(
                clean_response,
                voice='Polly.Joanna',
                language='en-US'
            )
            
        except Exception as e:
            logger.error(f"❌ Error processing chatbot response: {e}", exc_info=True)
            response.say(
                "I've noted your issue and created a support ticket. A technician will contact you shortly.",
                voice='Polly.Joanna'
            )
        
        # Ask if they need more help
        response.pause(length=1)
        gather = Gather(
            num_digits=1,
            action='/voice/followup',
            timeout=5
        )
        gather.say(
            "Press 1 for more help, or press 2 to end this call.",
            voice='Polly.Joanna'
        )
        response.append(gather)
        
        # Default if no input
        response.say("Thank you for calling. Goodbye!", voice='Polly.Joanna')
        response.hangup()
        
        logger.info(f"✅ TwiML response sent successfully")
        
        return str(response), 200, {'Content-Type': 'text/xml'}
        
    except Exception as e:
        logger.error(f"❌ Error in /voice/process_speech: {e}", exc_info=True)
        
        # Emergency fallback
        response = VoiceResponse()
        response.say(
            "I've received your request and will have a technician contact you soon. Thank you.",
            voice='Polly.Joanna'
        )
        response.hangup()
        return str(response), 200, {'Content-Type': 'text/xml'}


@app.route('/voice/followup', methods=['POST'])
def voice_followup():
    """Handle follow-up menu"""
    try:
        digits = request.form.get('Digits', '')
        
        response = VoiceResponse()
        
        if digits == '1':
            # User needs more help - restart
            gather = Gather(
                input='speech',
                action='/voice/process_speech',
                speech_timeout='auto',
                language='en-US',
            )
            gather.say(
                "Okay, please describe your issue again.",
                voice='Polly.Joanna'
            )
            response.append(gather)
        else:
            # End call
            response.say(
                "Thank you for calling B H E I T Support. Goodbye!",
                voice='Polly.Joanna'
            )
            response.hangup()
        
        return str(response), 200, {'Content-Type': 'text/xml'}
        
    except Exception as e:
        logger.error(f"❌ Error in /voice/followup: {e}", exc_info=True)
        response = VoiceResponse()
        response.say("Goodbye!", voice='Polly.Joanna')
        response.hangup()
        return str(response), 200, {'Content-Type': 'text/xml'}


# ============================================================================
# MONITORING ENDPOINTS (Optional)
# ============================================================================

@app.route('/api/sessions/active', methods=['GET'])
def get_active_sessions():
    """Get list of active sessions (for monitoring dashboard)"""
    try:
        sessions = bot.get_active_sessions()
        return jsonify({
            "active_sessions": sessions,
            "count": len(sessions),
            "timestamp": datetime.now().isoformat()
        }), 200
    except Exception as e:
        logger.error(f"❌ Error in /api/sessions/active: {e}", exc_info=True)
        return jsonify({
            "error": "Internal server error"
        }), 500


# ============================================================================
# RUN SERVER
# ============================================================================

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 5000))
    logger.info(f"🚀 Starting server on port {port}...")
    app.run(host='0.0.0.0', port=port, debug=True)