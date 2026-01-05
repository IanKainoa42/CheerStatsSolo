import AuthenticationServices
import CoreData
import Foundation
import SwiftUI

// MARK: - Authentication State

enum AuthenticationState: Equatable, Sendable {
    case unknown
    case authenticated
    case unauthenticated
}

// MARK: - Authentication Service

@MainActor
@Observable
final class AuthenticationService {
    var state: AuthenticationState = .unknown
    var currentUser: User?

    private let context: NSManagedObjectContext

    init() {
        self.context = PersistenceController.shared.container.viewContext
        Task {
            await checkExistingAuth()
        }
    }

    // MARK: - Check Existing Auth

    private func checkExistingAuth() async {
        // Check UserDefaults for stored Apple User ID
        guard let storedAppleUserID = UserDefaults.standard.string(forKey: "appleUserID") else {
            state = .unauthenticated
            return
        }

        // Verify the credential is still valid with Apple
        let provider = ASAuthorizationAppleIDProvider()

        do {
            let credentialState = try await provider.credentialState(forUserID: storedAppleUserID)
            switch credentialState {
            case .authorized:
                // Find or create user in Core Data
                if let user = findUser(appleUserID: storedAppleUserID) {
                    currentUser = user
                    state = .authenticated
                } else {
                    state = .unauthenticated
                }
            case .revoked, .notFound:
                signOut()
            default:
                state = .unauthenticated
            }
        } catch {
            print("Error checking credential state: \(error)")
            state = .unauthenticated
        }
    }

    // MARK: - Sign In with Apple

    func handleSignInResult(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard
                let appleIDCredential = authorization.credential
                    as? ASAuthorizationAppleIDCredential
            else {
                return
            }

            let userID = appleIDCredential.user
            let fullName = appleIDCredential.fullName
            let displayName = [fullName?.givenName, fullName?.familyName]
                .compactMap { $0 }
                .joined(separator: " ")

            // Store the Apple User ID
            UserDefaults.standard.set(userID, forKey: "appleUserID")

            // Find existing user or create new one
            let user =
                findUser(appleUserID: userID)
                ?? createUser(
                    appleUserID: userID,
                    displayName: displayName.isEmpty ? nil : displayName
                )

            // Associate existing skills with this user
            associateExistingSkills(with: user)

            currentUser = user
            state = .authenticated

            saveContext()

        case .failure(let error):
            print("Sign in with Apple failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Sign Out

    func signOut() {
        UserDefaults.standard.removeObject(forKey: "appleUserID")
        currentUser = nil
        state = .unauthenticated
    }

    // MARK: - User Management

    private func findUser(appleUserID: String) -> User? {
        let request: NSFetchRequest<User> = User.fetchRequest()
        request.predicate = NSPredicate(format: "appleUserID == %@", appleUserID)
        request.fetchLimit = 1

        do {
            return try context.fetch(request).first
        } catch {
            print("Error fetching user: \(error)")
            return nil
        }
    }

    private func createUser(appleUserID: String, displayName: String?) -> User {
        let user = User.create(
            appleUserID: appleUserID,
            displayName: displayName,
            in: context
        )
        return user
    }

    /// Associate any existing orphan skills with the newly authenticated user
    private func associateExistingSkills(with user: User) {
        let request: NSFetchRequest<Skill> = Skill.fetchRequest()
        request.predicate = NSPredicate(format: "owner == nil")

        do {
            let orphanSkills = try context.fetch(request)
            for skill in orphanSkills {
                skill.owner = user
            }
        } catch {
            print("Error associating skills: \(error)")
        }
    }

    private func saveContext() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("Error saving context: \(error)")
        }
    }
}

// MARK: - Sign In Button View

struct SignInWithAppleButtonView: View {
    @Environment(AuthenticationService.self) var authService

    var body: some View {
        SignInWithAppleButton(.signIn) { request in
            request.requestedScopes = [.fullName, .email]
        } onCompletion: { result in
            authService.handleSignInResult(result)
        }
        .signInWithAppleButtonStyle(.white)
        .frame(height: 50)
        .cornerRadius(12)
    }
}

// MARK: - Authentication View

struct AuthenticationView: View {
    @Environment(AuthenticationService.self) var authService
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        ZStack {
            // Background
            Color(red: 0.08, green: 0.08, blue: 0.1)
                .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // App icon / creature
                Image("creature_stage3_happy")
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 128, height: 128)
                    .shadow(color: .cyan.opacity(0.5), radius: 20)

                // Title
                VStack(spacing: 8) {
                    Text("CheerStats")
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)

                    Text("Join your stunt group")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }

                Spacer()

                // Sign in button
                VStack(spacing: 16) {
                    SignInWithAppleButtonView()
                        .frame(maxWidth: 280)

                    // Skip for now option
                    Button("Continue without account") {
                        // Create anonymous local user
                        authService.state = .unauthenticated
                    }
                    .font(.footnote)
                    .foregroundColor(.gray)
                }
                .padding(.bottom, 50)
            }
            .padding()
        }
    }
}

#Preview {
    AuthenticationView()
        .environment(AuthenticationService())
}
