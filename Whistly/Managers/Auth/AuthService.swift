import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import FirebaseCore

// MARK: - Auth Service
@Observable
class AuthService {
    var currentUser: User?
    var isAuthenticated: Bool {
        currentUser != nil
    }
    
    private var authStateListener: AuthStateDidChangeListenerHandle?
    
    private var auth: Auth? {
        guard FirebaseApp.app() != nil else {
            return nil
        }
        return Auth.auth()
    }
    
    private var db: Firestore? {
        guard FirebaseApp.app() != nil else {
            return nil
        }
        return Firestore.firestore()
    }
    
    init() {
        setupAuthListener()
    }
    
    deinit {
        if let listener = authStateListener, let auth = auth {
            auth.removeStateDidChangeListener(listener)
        }
    }
    
    private func setupAuthListener() {
        guard let auth = auth else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.setupAuthListener()
            }
            return
        }
        
        authStateListener = auth.addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                if let previousUser = self?.currentUser, user == nil {
                    print("⚠️ Пользователь вышел из системы: \(previousUser.uid)")
                } else if let newUser = user, self?.currentUser == nil {
                    print("✅ Пользователь вошел в систему: \(newUser.uid)")
                } else if let newUser = user, let oldUser = self?.currentUser, newUser.uid != oldUser.uid {
                    print("🔄 Пользователь изменился: \(oldUser.uid) -> \(newUser.uid)")
                }
                self?.currentUser = user
            }
        }
        currentUser = auth.currentUser
        if let user = currentUser {
            print("🔐 Текущий пользователь при инициализации: \(user.uid)")
        } else {
            print("ℹ️ Пользователь не авторизован при инициализации")
        }
    }
    
    private func refreshTokenIfNeeded() async throws {
        guard let user = currentUser else {
            print("❌ refreshTokenIfNeeded: currentUser == nil")
            throw AuthError.notAuthenticated
        }
        
        do {
            let token = try await user.getIDToken(forcingRefresh: false)
            print("✅ Токен получен (без принудительного обновления)")
        } catch {
            print("⚠️ Ошибка получения токена, пытаемся обновить: \(error.localizedDescription)")
            do {
                let token = try await user.getIDToken(forcingRefresh: true)
                print("✅ Токен обновлен принудительно")
            } catch {
                print("❌ Не удалось обновить токен: \(error.localizedDescription)")
                throw error
            }
        }
    }
    
    // MARK: - Регистрация
    func signUp(email: String, password: String) async throws {
        guard let auth = auth else {
            throw AuthError.firebaseNotConfigured
        }
        let result = try await auth.createUser(withEmail: email, password: password)
        currentUser = result.user
    }
    
    // MARK: - Вход
    func signIn(email: String, password: String) async throws {
        guard let auth = auth else {
            throw AuthError.firebaseNotConfigured
        }
        let result = try await auth.signIn(withEmail: email, password: password)
        currentUser = result.user
    }
    
    // MARK: - Выход
    func signOut() throws {
        guard let auth = auth else {
            throw AuthError.firebaseNotConfigured
        }
        try auth.signOut()
        currentUser = nil
    }
    
    // MARK: - Сброс пароля
    func resetPassword(email: String) async throws {
        guard let auth = auth else {
            throw AuthError.firebaseNotConfigured
        }
        try await auth.sendPasswordReset(withEmail: email)
    }
    
    // MARK: - Сохранение данных в Firestore
    func saveToCloud<T: Codable>(data: T, collection: String) async throws {
        guard let db = db else {
            print("❌ Firebase не настроен")
            throw AuthError.firebaseNotConfigured
        }
        guard let userId = currentUser?.uid else {
            print("❌ Пользователь не авторизован")
            throw AuthError.notAuthenticated
        }
        
        try await refreshTokenIfNeeded()
        
        print("🔐 User ID: \(userId)")
        print("📝 Коллекция: \(collection)")
        
        print("🔄 Преобразование данных для Firestore...")
        let firestoreEncoder = Firestore.Encoder()
        let encodedData = try firestoreEncoder.encode(data)
        print("✅ Данные преобразованы для Firestore")
        print("📋 Ключи: \(encodedData.keys.joined(separator: ", "))")
        
        do {
            print("💾 Отправка в Firestore...")
            print("   Путь: \(collection)/\(userId)")
        
        try await db.collection(collection)
            .document(userId)
                .setData(encodedData, merge: true)
            
            print("✅ Данные успешно сохранены в Firestore")
        } catch {
            print("❌ Ошибка при сохранении в Firestore:")
            print("   Тип ошибки: \(type(of: error))")
            print("   Описание: \(error.localizedDescription)")
            if let nsError = error as NSError? {
                print("   Код ошибки: \(nsError.code)")
                print("   Домен: \(nsError.domain)")
                print("   UserInfo: \(nsError.userInfo)")
            }
            throw error
        }
    }
    
    // MARK: - Загрузка данных из Firestore
    func loadFromCloud<T: Codable>(collection: String, type: T.Type) async throws -> T? {
        guard let db = db else {
            print("❌ Firebase не настроен")
            throw AuthError.firebaseNotConfigured
        }
        guard let userId = currentUser?.uid else {
            print("❌ Пользователь не авторизован")
            throw AuthError.notAuthenticated
        }
        
        try await refreshTokenIfNeeded()
        
        print("📥 Загрузка из Firestore...")
        print("   Путь: \(collection)/\(userId)")
        
        let document = try await db.collection(collection)
            .document(userId)
            .getDocument()
        
        guard document.exists, let data = document.data() else {
            print("⚠️ Документ не существует или пуст")
            return nil
        }
        
        print("✅ Данные получены из Firestore")
        print("📋 Ключи: \(data.keys.joined(separator: ", "))")
        
        let firestoreDecoder = Firestore.Decoder()
        let decodedData = try firestoreDecoder.decode(T.self, from: data)
        
        print("✅ Данные декодированы")
        return decodedData
    }
}

// MARK: - Auth Error
enum AuthError: LocalizedError {
    case notAuthenticated
    case firebaseNotConfigured
    case serializationError
    
    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Пользователь не авторизован"
        case .firebaseNotConfigured:
            return "Firebase не настроен"
        case .serializationError:
            return "Ошибка сериализации данных"
        }
    }
}
