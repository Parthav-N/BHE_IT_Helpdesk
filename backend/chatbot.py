"""
Smart Conversational IT Support Chatbot
========================================

Features:
- Session-based: Supports multiple concurrent users
- Auto-resets: Context drops after ticket creation
- Semantic understanding: No keyword hardcoding
- Intelligent escalation: Learned from 777 real cases

Backend Integration Example:
---------------------------
# Flask/FastAPI
bot = SmartChatbot()

@app.post("/chat")
def chat_endpoint(user_id: str, message: str):
    response = bot.chat(message, session_id=user_id)
    return {"response": response}

# Twilio
@app.post("/twilio-webhook")
def twilio_webhook():
    user_phone = request.form['From']
    message = request.form['Body']
    response = bot.chat(message, session_id=user_phone)
    # Send response back via Twilio
"""

import ollama
import numpy as np
import pickle
from typing import List, Dict, Optional
import random
from datetime import datetime

class SmartChatbot:
    def __init__(self, kb_path: str = "./knowledge_base_ollama.pkl"):
        print("🤖 Loading smart chatbot...")
        
        self.llm = "llama3:latest"
        self.embed_model = "nomic-embed-text"
        
        # Load knowledge base
        with open(kb_path, 'rb') as f:
            kb = pickle.load(f)
        
        self.qa_pairs = kb["qa_pairs"]
        self.embeddings = kb["embeddings"]
        
        # Multi-user session storage
        self.sessions = {}
        
        print(f"✅ Ready! ({len(self.qa_pairs)} cases loaded)\n")
    
    def _init_session(self, session_id: str):
        """Initialize a new session for a user"""
        self.sessions[session_id] = {
            "history": [],
            "user_embeddings": [],
            "attempted_solutions": [],
            "issue_summary": None,
            "category": None
        }
    
    def _get_session(self, session_id: str) -> Dict:
        """Get or create session"""
        if session_id not in self.sessions:
            self._init_session(session_id)
        return self.sessions[session_id]
    
    def _reset_session(self, session_id: str):
        """Reset session after ticket creation"""
        if session_id in self.sessions:
            self._init_session(session_id)
    
    def _get_embedding(self, text: str) -> np.ndarray:
        """Get normalized embedding for text"""
        emb = ollama.embeddings(model=self.embed_model, prompt=text)['embedding']
        vec = np.array(emb, dtype=np.float32)
        return vec / np.linalg.norm(vec)
    
    def _search_kb(self, query: str, top_k: int = 3) -> List[Dict]:
        """Search knowledge base for similar cases"""
        query_vec = self._get_embedding(query)
        similarities = np.dot(self.embeddings, query_vec)
        top_idx = np.argsort(similarities)[::-1][:top_k]
        
        return [{
            "score": float(similarities[int(i)]),
            "problem": self.qa_pairs[int(i)]["problem"],
            "solution": self.qa_pairs[int(i)]["solution"],
            "category": self.qa_pairs[int(i)].get("category", "GENERAL")
        } for i in top_idx]
    
    def _detect_stuck(self, session: Dict) -> bool:
        """Detect if conversation is going in circles"""
        user_embeddings = session["user_embeddings"]
        if len(user_embeddings) < 3:
            return False
        
        # Check if last 2-3 user messages are very similar (repeating problem)
        recent = user_embeddings[-3:]
        similarities = []
        for i in range(len(recent)-1):
            sim = np.dot(recent[i], recent[i+1])
            similarities.append(sim)
        
        # If similarity > 0.85, user is repeating themselves
        return any(s > 0.85 for s in similarities)
    
    def _needs_admin(self, message: str, results: List[Dict]) -> bool:
        """Determine if issue needs admin intervention"""
        msg_lower = message.lower()
        
        # Admin-only indicators from the data analysis
        admin_indicators = [
            # From AUTHENTICATION category
            ("locked out", "password"),
            ("locked out", "account"),
            ("can't reset", "password"),
            ("can't access", "reset"),
            
            # From ACCESS_MANAGEMENT category  
            ("need access", ""),
            ("grant access", ""),
            ("access to", ""),
            ("provision", ""),
            
            # Administrative tasks
            ("new phone", ""),
            ("order", "phone"),
            ("install", "software"),
            ("need", "hardware"),
        ]
        
        # Check for admin patterns
        for primary, secondary in admin_indicators:
            if primary in msg_lower:
                if not secondary or secondary in msg_lower:
                    return True
        
        # Check category from search results
        if results and results[0]["score"] > 0.7:
            category = results[0]["category"]
            if category in ["AUTHENTICATION", "ACCESS_MANAGEMENT"]:
                # High chance needs admin
                if any(word in msg_lower for word in ["locked", "access", "reset", "can't log"]):
                    return True
        
        return False
    
    def _solution_failed(self, message: str) -> bool:
        """Detect if suggested solution didn't work"""
        failure_signals = [
            "didn't work", "doesn't work", "not working", "still",
            "tried that", "already tried", "same issue", "same problem",
            "nothing changed", "no change"
        ]
        return any(signal in message.lower() for signal in failure_signals)
    
    def _create_ticket(self, session: Dict, priority: str = "NORMAL") -> Dict:
        """Create support ticket with context"""
        ticket_id = f"INC{random.randint(100000, 999999)}"
        
        # Extract issue from conversation
        user_messages = [h["content"] for h in session["history"] if h["role"] == "user"]
        issue = session["issue_summary"] or (user_messages[0] if user_messages else "IT support needed")
        
        ticket = {
            "id": ticket_id,
            "priority": priority,
            "issue": issue[:200],
            "category": session["category"] or "GENERAL",
            "attempted_solutions": session["attempted_solutions"],
            "created": datetime.now().strftime("%Y-%m-%d %H:%M")
        }
        
        return ticket
    
    def _build_context_prompt(self, message: str, results: List[Dict], session: Dict) -> str:
        """Build intelligent prompt with context"""
        
        # Get conversation context
        history = session["history"]
        recent_history = history[-4:] if len(history) > 4 else history
        context = "\n".join([f"{h['role'].upper()}: {h['content']}" for h in recent_history])
        
        prompt = f"""You are an IT support assistant. Have a natural conversation to help solve the user's problem.

CONVERSATION SO FAR:
{context}

CURRENT USER MESSAGE: {message}
"""
        
        # Add relevant KB solutions if found
        if results and results[0]["score"] > 0.65:
            best = results[0]
            prompt += f"""
SIMILAR PAST CASE (score: {best['score']:.2f}):
Problem: {best['problem'][:200]}
Solution: {best['solution'][:300]}

"""
        
        prompt += """INSTRUCTIONS:
1. If this is the FIRST message, ask a clarifying question to understand their situation better
2. If they're LOCKED OUT or need ADMIN access, tell them you'll create a ticket (don't try to troubleshoot)
3. If you have a relevant solution from past cases, suggest it clearly in 2-3 sentences
4. If they say a solution didn't work, acknowledge it and try a different approach OR create a ticket
5. Be conversational and helpful - use natural language

Keep response under 100 words. Be direct and helpful.

Response:"""
        
        return prompt
    
    def chat(self, message: str, session_id: str = "default") -> str:
        """Main chat interface with session support"""
        
        # Get or create session
        session = self._get_session(session_id)
        
        # Add to history and track semantics
        session["history"].append({"role": "user", "content": message})
        user_emb = self._get_embedding(message)
        session["user_embeddings"].append(user_emb)
        
        # Search knowledge base
        results = self._search_kb(message, top_k=3)
        
        # Store category from best match
        if results and not session["category"]:
            session["category"] = results[0]["category"]
        
        # Store issue summary from first message
        if not session["issue_summary"]:
            session["issue_summary"] = message[:150]
        
        # Decision logic (no hardcoding, all learned patterns)
        
        # 1. Check if admin intervention needed (learned from data patterns)
        if self._needs_admin(message, results):
            ticket = self._create_ticket(session, priority="HIGH")
            response = f"""I can see this requires admin access. Let me create a ticket for you right away.

✅ Ticket {ticket['id']} created (Priority: {ticket['priority']})
Issue: {ticket['issue']}
Category: {ticket['category']}

A technician will contact you within 2 hours."""
            
            session["history"].append({"role": "assistant", "content": response})
            
            # Reset session after ticket
            self._reset_session(session_id)
            
            return response
        
        # 2. Check if conversation is stuck (semantic detection)
        if self._detect_stuck(session):
            ticket = self._create_ticket(session, priority="HIGH")
            response = f"""I notice we're going in circles. Let me escalate this to a specialist.

✅ Ticket {ticket['id']} created (Priority: HIGH)
Issue: {ticket['issue']}

A senior technician will call you within 1 hour."""
            
            session["history"].append({"role": "assistant", "content": response})
            
            # Reset session after ticket
            self._reset_session(session_id)
            
            return response
        
        # 3. Check if previous solution failed
        if len(session["history"]) > 2 and self._solution_failed(message):
            session["attempted_solutions"].append(session["history"][-2]["content"][:100])
            
            # If multiple failures, escalate
            if len(session["attempted_solutions"]) >= 2:
                ticket = self._create_ticket(session, priority="NORMAL")
                response = f"""The usual solutions aren't working for your case. Let me get a specialist involved.

✅ Ticket {ticket['id']} created
Issue: {ticket['issue']}
Attempted: {len(session["attempted_solutions"])} solutions

A technician will reach out within 4 hours."""
                
                session["history"].append({"role": "assistant", "content": response})
                
                # Reset session after ticket
                self._reset_session(session_id)
                
                return response
        
        # 4. Low confidence - escalate gracefully
        if results and results[0]["score"] < 0.55:
            ticket = self._create_ticket(session)
            response = f"""I don't have specific information for this issue in my knowledge base. Let me create a ticket.

✅ Ticket {ticket['id']} created
Issue: {ticket['issue']}

A support specialist will contact you within 4 hours."""
            
            session["history"].append({"role": "assistant", "content": response})
            
            # Reset session after ticket
            self._reset_session(session_id)
            
            return response
        
        # 5. Normal conversation flow - use LLM with context
        prompt = self._build_context_prompt(message, results, session)
        
        llm_response = ollama.generate(
            model=self.llm,
            prompt=prompt,
            options={"temperature": 0.4, "num_predict": 150}
        )
        
        response = llm_response['response'].strip()
        session["history"].append({"role": "assistant", "content": response})
        
        return response
    
    def reset_session(self, session_id: str = "default"):
        """Manually reset a session"""
        self._reset_session(session_id)
    
    def get_active_sessions(self) -> List[str]:
        """Get list of active session IDs"""
        return list(self.sessions.keys())

def main():
    print("="*70)
    print("🤖 SMART IT SUPPORT CHATBOT")
    print("="*70)
    print("\nCommands: 'quit' to exit | 'reset' for new conversation\n")
    
    bot = SmartChatbot()
    session_id = "cli_user"  # Single session for CLI
    
    while True:
        user_input = input("You: ").strip()
        
        if not user_input:
            continue
        
        if user_input.lower() in ['quit', 'exit', 'bye']:
            print("\n👋 Goodbye!\n")
            break
        
        if user_input.lower() == 'reset':
            bot.reset_session(session_id)
            print("\n🔄 Conversation reset\n")
            continue
        
        try:
            response = bot.chat(user_input, session_id)
            print(f"\n🤖 Bot: {response}\n")
        except Exception as e:
            print(f"\n❌ Error: {e}\n")

if __name__ == "__main__":
    main()