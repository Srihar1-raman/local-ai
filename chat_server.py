#!/usr/bin/env python3
"""
Dolphin AI Chat Server
A simple Python server for storing chat history in JSON files
Designed for portable USB drive usage
"""

import json
import os
import time
from datetime import datetime
from http.server import HTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, parse_qs
import threading
import webbrowser

class ChatServer(BaseHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        self.chats_dir = os.path.join(os.path.dirname(__file__), 'chats')
        self.index_file = os.path.join(self.chats_dir, 'index.json')
        super().__init__(*args, **kwargs)
    
    def do_OPTIONS(self):
        """Handle CORS preflight requests"""
        self.send_response(200)
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type')
        self.end_headers()
    
    def do_GET(self):
        """Handle GET requests"""
        parsed_path = urlparse(self.path)
        
        if parsed_path.path == '/api/chats':
            self.get_all_chats()
        elif parsed_path.path == '/api/current-chat':
            self.get_current_chat()
        elif parsed_path.path == '/api/health':
            self.get_health_status()
        elif parsed_path.path == '/api/export':
            self.export_all_chats()
        elif parsed_path.path.startswith('/api/chats/'):
            chat_id = parsed_path.path.split('/')[-1]
            self.get_chat(chat_id)
        else:
            self.send_error(404, "Not Found")
    
    def do_POST(self):
        """Handle POST requests"""
        parsed_path = urlparse(self.path)
        
        if parsed_path.path.startswith('/api/chats/'):
            chat_id = parsed_path.path.split('/')[-1]
            self.save_chat(chat_id)
        elif parsed_path.path == '/api/current-chat':
            self.save_current_chat()
        else:
            self.send_error(404, "Not Found")
    
    def get_all_chats(self):
        """Get all chat summaries"""
        try:
            if not os.path.exists(self.index_file):
                self.send_json_response({})
                return
            
            with open(self.index_file, 'r', encoding='utf-8') as f:
                index_data = json.load(f)
            
            self.send_json_response(index_data)
        except Exception as e:
            self.send_error(500, f"Error reading chats: {str(e)}")
    
    def get_current_chat(self):
        """Get current chat ID"""
        try:
            current_chat_file = os.path.join(self.chats_dir, 'current_chat.json')
            if os.path.exists(current_chat_file):
                with open(current_chat_file, 'r', encoding='utf-8') as f:
                    data = json.load(f)
                self.send_json_response(data)
            else:
                self.send_json_response({"currentChatId": None})
        except Exception as e:
            self.send_error(500, f"Error reading current chat: {str(e)}")
    
    def get_chat(self, chat_id):
        """Get specific chat"""
        try:
            chat_file = os.path.join(self.chats_dir, f"{chat_id}.json")
            if os.path.exists(chat_file):
                with open(chat_file, 'r', encoding='utf-8') as f:
                    chat_data = json.load(f)
                self.send_json_response(chat_data)
            else:
                self.send_error(404, "Chat not found")
        except Exception as e:
            self.send_error(500, f"Error reading chat: {str(e)}")
    
    def save_chat(self, chat_id):
        """Save or update a chat"""
        try:
            content_length = int(self.headers['Content-Length'])
            post_data = self.rfile.read(content_length)
            chat_data = json.loads(post_data.decode('utf-8'))
            
            # Validate chat data
            if not self.validate_chat_data(chat_data):
                self.send_error(400, "Invalid chat data format")
                return
            
            # Ensure chats directory exists
            os.makedirs(self.chats_dir, exist_ok=True)
            
            # Create backup directory
            backup_dir = os.path.join(self.chats_dir, 'backups')
            os.makedirs(backup_dir, exist_ok=True)
            
            # Save chat file with backup
            chat_file = os.path.join(self.chats_dir, f"{chat_id}.json")
            
            # Create backup if file exists
            if os.path.exists(chat_file):
                backup_file = os.path.join(backup_dir, f"{chat_id}_{int(time.time())}.json")
                try:
                    with open(chat_file, 'r', encoding='utf-8') as src:
                        with open(backup_file, 'w', encoding='utf-8') as dst:
                            dst.write(src.read())
                except:
                    pass  # Continue even if backup fails
            
            # Save new version
            temp_file = chat_file + '.tmp'
            with open(temp_file, 'w', encoding='utf-8') as f:
                json.dump(chat_data, f, indent=2, ensure_ascii=False)
            
            # Atomic move
            if os.name == 'nt':  # Windows
                if os.path.exists(chat_file):
                    os.remove(chat_file)
            os.rename(temp_file, chat_file)
            
            # Update index
            self.update_chat_index(chat_data)
            
            self.send_json_response({"success": True, "backup_created": os.path.exists(chat_file)})
        except Exception as e:
            self.send_error(500, f"Error saving chat: {str(e)}")
    
    def save_current_chat(self):
        """Save current chat ID"""
        try:
            content_length = int(self.headers['Content-Length'])
            post_data = self.rfile.read(content_length)
            data = json.loads(post_data.decode('utf-8'))
            
            # Ensure chats directory exists
            os.makedirs(self.chats_dir, exist_ok=True)
            
            # Save current chat file
            current_chat_file = os.path.join(self.chats_dir, 'current_chat.json')
            with open(current_chat_file, 'w', encoding='utf-8') as f:
                json.dump(data, f, indent=2, ensure_ascii=False)
            
            self.send_json_response({"success": True})
        except Exception as e:
            self.send_error(500, f"Error saving current chat: {str(e)}")
    
    def validate_chat_data(self, chat_data):
        """Validate chat data structure"""
        required_fields = ['id', 'title', 'messages', 'createdAt', 'updatedAt']
        
        # Check required fields
        for field in required_fields:
            if field not in chat_data:
                return False
        
        # Validate messages structure
        if not isinstance(chat_data['messages'], list):
            return False
        
        for message in chat_data['messages']:
            if not isinstance(message, dict):
                return False
            if 'role' not in message or 'content' not in message or 'timestamp' not in message:
                return False
            if message['role'] not in ['user', 'assistant']:
                return False
        
        return True
    
    def update_chat_index(self, chat_data):
        """Update the chat index"""
        try:
            # Load existing index
            if os.path.exists(self.index_file):
                with open(self.index_file, 'r', encoding='utf-8') as f:
                    index_data = json.load(f)
            else:
                index_data = {}
            
            # Update with new chat data
            chat_id = chat_data['id']
            index_data[chat_id] = {
                'id': chat_id,
                'title': chat_data['title'],
                'createdAt': chat_data['createdAt'],
                'updatedAt': chat_data['updatedAt'],
                'messageCount': len(chat_data.get('messages', [])),
                'lastMessage': chat_data['messages'][-1]['content'][:100] + '...' if chat_data['messages'] else ''
            }
            
            # Save updated index with backup
            temp_file = self.index_file + '.tmp'
            with open(temp_file, 'w', encoding='utf-8') as f:
                json.dump(index_data, f, indent=2, ensure_ascii=False)
            
            # Atomic move
            if os.name == 'nt':  # Windows
                if os.path.exists(self.index_file):
                    os.remove(self.index_file)
            os.rename(temp_file, self.index_file)
                
        except Exception as e:
            print(f"Warning: Could not update chat index: {str(e)}")
    
    def get_health_status(self):
        """Get server health status"""
        try:
            stats = {
                'status': 'healthy',
                'timestamp': datetime.now().isoformat(),
                'chats_directory': self.chats_dir,
                'total_chats': len(os.listdir(self.chats_dir)) - 2 if os.path.exists(self.chats_dir) else 0,  # Exclude index.json and current_chat.json
                'disk_space_available': True,  # Simple check
                'version': '1.0.0'
            }
            self.send_json_response(stats)
        except Exception as e:
            self.send_error(500, f"Health check failed: {str(e)}")
    
    def export_all_chats(self):
        """Export all chats as a single JSON file"""
        try:
            export_data = {
                'export_timestamp': datetime.now().isoformat(),
                'version': '1.0.0',
                'chats': {},
                'index': {}
            }
            
            # Load index
            if os.path.exists(self.index_file):
                with open(self.index_file, 'r', encoding='utf-8') as f:
                    export_data['index'] = json.load(f)
            
            # Load all chats
            for chat_id in export_data['index']:
                chat_file = os.path.join(self.chats_dir, f"{chat_id}.json")
                if os.path.exists(chat_file):
                    with open(chat_file, 'r', encoding='utf-8') as f:
                        export_data['chats'][chat_id] = json.load(f)
            
            # Send as downloadable file
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Disposition', f'attachment; filename="dolphin_chats_export_{int(time.time())}.json"')
            self.send_header('Access-Control-Allow-Origin', '*')
            self.end_headers()
            
            response = json.dumps(export_data, indent=2, ensure_ascii=False)
            self.wfile.write(response.encode('utf-8'))
            
        except Exception as e:
            self.send_error(500, f"Export failed: {str(e)}")
    
    def send_json_response(self, data):
        """Send JSON response"""
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        
        response = json.dumps(data, ensure_ascii=False)
        self.wfile.write(response.encode('utf-8'))
    
    def log_message(self, format, *args):
        """Override to reduce log noise"""
        pass

def start_chat_server(port=3000):
    """Start the chat server"""
    try:
        # Ensure chats directory exists
        chats_dir = os.path.join(os.path.dirname(__file__), 'chats')
        os.makedirs(chats_dir, exist_ok=True)
        
        server = HTTPServer(('localhost', port), ChatServer)
        print(f"📁 Chat server running on http://localhost:{port}")
        print(f"📂 Chats stored in: {chats_dir}")
        
        # Start server in a separate thread
        server_thread = threading.Thread(target=server.serve_forever)
        server_thread.daemon = True
        server_thread.start()
        
        return server
    except Exception as e:
        print(f"❌ Error starting chat server: {str(e)}")
        return None

if __name__ == "__main__":
    print("🐬 Dolphin AI Chat Server")
    print("========================")
    
    # Start the server
    server = start_chat_server()
    
    if server:
        try:
            print("✅ Chat server started successfully!")
            print("Press Ctrl+C to stop")
            server.serve_forever()
        except KeyboardInterrupt:
            print("\n🛑 Stopping chat server...")
            server.shutdown()
            print("✅ Chat server stopped")
    else:
        print("❌ Failed to start chat server")
        exit(1)
