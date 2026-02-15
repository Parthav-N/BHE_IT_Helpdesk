#!/bin/bash

echo "🚀 Starting IT Support Chatbot Demo Server..."
echo "=============================================="

# Check if Ollama is running
if ! pgrep -x "ollama" > /dev/null; then
    echo "📦 Starting Ollama..."
    ollama serve &
    sleep 3
fi

# Check if models are available
echo "🔍 Checking Ollama models..."
ollama list | grep -q "llama3" || echo "⚠️  Warning: llama3 model not found. Run 'ollama pull llama3'"
ollama list | grep -q "nomic-embed-text" || echo "⚠️  Warning: nomic-embed-text not found. Run 'ollama pull nomic-embed-text'"

# Install requirements if needed
if [ ! -d "venv" ]; then
    echo "📦 Creating virtual environment..."
    python3 -m venv venv
    source venv/bin/activate
    pip install -r requirements.txt
else
    source venv/bin/activate
fi

# Start Flask
echo "🌐 Starting Flask server..."
python app.py &
FLASK_PID=$!

sleep 3

# Start ngrok
echo "🌍 Starting ngrok..."
echo "=============================================="
ngrok http 5000

# Cleanup on exit
trap "kill $FLASK_PID" EXIT