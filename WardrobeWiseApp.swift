import SwiftUI
import UIKit
import Foundation

// MARK: - Models

struct Profile: Codable {
    var name: String
    var age: Int
    var preferredStyle: String
}

struct ClothingItem: Identifiable, Codable {
    let id: UUID
    var name: String
    var type: String
    var tags: [String]
    var imagePath: String
    var material: String
    var wearCount: Int
    
    init(name: String, type: String, tags: [String], imagePath: String, material: String) {
        self.id = UUID()
        self.name = name
        self.type = type
        self.tags = tags
        self.imagePath = imagePath
        self.material = material
        self.wearCount = 0
    }
}

struct Outfit: Identifiable {
    let id = UUID()
    let name: String
    let items: [ClothingItem]
    let styleScore: Int
    let sustainabilityScore: Int
}

// MARK: - Stores

class ProfileStore: ObservableObject {
    @Published var profile: Profile? { didSet { saveProfile() } }
    private let filename = "profile.json"
    
    init() { loadProfile() }
    
    func saveProfile() {
        guard let profile = profile else { return }
        if let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent(filename),
           let data = try? JSONEncoder().encode(profile) {
            try? data.write(to: url)
        }
    }
    
    func loadProfile() {
        guard let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent(filename),
              let data = try? Data(contentsOf: url),
              let loaded = try? JSONDecoder().decode(Profile.self, from: data) else { return }
        self.profile = loaded
    }
}

class WardrobeStore: ObservableObject {
    @Published var items: [ClothingItem] = [] { didSet { saveItems() } }
    private let filename = "wardrobe.json"
    
    init() {
        loadItems()
        if items.isEmpty { loadSampleItems() }
    }
    
    func saveItems() {
        if let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent(filename),
           let data = try? JSONEncoder().encode(items) {
            try? data.write(to: url)
        }
    }
    
    func loadItems() {
        guard let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent(filename),
              let data = try? Data(contentsOf: url),
              let loaded = try? JSONDecoder().decode([ClothingItem].self, from: data) else { return }
        self.items = loaded
    }
    
    func loadSampleItems() {
        let sample = [
            ClothingItem(name: "Blue Shirt", type: "Shirt", tags: ["casual"], imagePath: "sample1", material: "Cotton"),
            ClothingItem(name: "Black Pants", type: "Pants", tags: ["casual"], imagePath: "sample2", material: "Denim"),
            ClothingItem(name: "Red Jacket", type: "Jacket", tags: ["streetwear"], imagePath: "sample3", material: "Polyester")
        ]
        self.items = sample
    }
}

// MARK: - App State

class AppState: ObservableObject {
    @Published var currentWeather: String? = nil
}

// MARK: - Outfit Engine

struct OutfitEngine {
    
    static let trendingStyles = ["Casual Chic", "Streetwear", "Athleisure", "Boho", "Minimalist"]
    
    static func generateOutfits(profile: Profile?, wardrobe: [ClothingItem], weather: String?) -> [Outfit] {
        guard let profile = profile else { return [] }
        
        var filtered = wardrobe.filter { item in
            if profile.age < 20 && item.type.lowercased().contains("suit") { return false }
            return true
        }
        
        // Weather-based filtering
        if let weather = weather {
            filtered = filtered.filter { item in
                switch weather {
                case "Cold", "Rainy":
                    return item.type.lowercased().contains("jacket") ||
                           item.type.lowercased().contains("pants") ||
                           item.type.lowercased().contains("shirt")
                case "Cool":
                    return item.type.lowercased().contains("shirt") || item.type.lowercased().contains("jacket")
                case "Warm","Hot":
                    return item.type.lowercased().contains("t-shirt") ||
                           item.type.lowercased().contains("shorts") ||
                           item.type.lowercased().contains("shirt")
                default: return true
                }
            }
        }
        
        func styleScore(for item: ClothingItem) -> Int {
            var score = 0
            for trend in trendingStyles {
                if item.tags.contains(where: { $0.lowercased().contains(trend.lowercased().split(separator: " ").first ?? "") }) {
                    score += 5
                }
            }
            if item.tags.contains(where: { $0.lowercased().contains(profile.preferredStyle.lowercased()) }) {
                score += 5
            }
            return score
        }
        
        let tops = filtered.filter { item in
            let lower = item.type.lowercased()
            return lower.contains("shirt") || lower.contains("t-shirt") || lower.contains("dress")
        }
        let bottoms = filtered.filter { item in
            let lower = item.type.lowercased()
            return lower.contains("pants") || lower.contains("shorts") || lower.contains("skirt")
        }
        let jackets = filtered.filter { item in
            item.type.lowercased().contains("jacket")
        }
        
        func makeOutfit(name: String) -> Outfit {
            var items: [ClothingItem] = []
            if let top = tops.max(by: { styleScore(for: $0) < styleScore(for: $1) }) { items.append(top) }
            if let bottom = bottoms.max(by: { styleScore(for: $0) < styleScore(for: $1) }) { items.append(bottom) }
            if let jacket = jackets.max(by: { styleScore(for: $0) < styleScore(for: $1) }) { items.append(jacket) }
            
            let styleScoreSum = items.map { styleScore(for: $0) }.reduce(0,+)
            let sustainabilityScore = score(items: items)
            return Outfit(name: name, items: items, styleScore: styleScoreSum, sustainabilityScore: sustainabilityScore)
        }
        
        return [
            makeOutfit(name: "Comfy"),
            makeOutfit(name: "Dressy"),
            makeOutfit(name: "Chill")
        ]
    }
    
    static func score(items: [ClothingItem]) -> Int {
        guard !items.isEmpty else { return 50 }
        let total = items.reduce(0) { result, item in
            result + (10 - item.wearCount)
        }
        return min(max(total, 0), 100)
    }
}

// MARK: - Image Picker

struct ImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    var completion: (UIImage?) -> Void
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        picker.sourceType = .photoLibrary
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator { Coordinator(self, completion: completion) }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var parent: ImagePicker
        var completion: (UIImage?) -> Void
        
        init(_ parent: ImagePicker, completion: @escaping (UIImage?) -> Void) {
            self.parent = parent
            self.completion = completion
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            let img = info[.originalImage] as? UIImage
            parent.image = img
            completion(img)
            picker.dismiss(animated: true)
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            completion(nil)
            picker.dismiss(animated: true)
        }
    }
}

// MARK: - Views

struct OnboardingView: View {
    @EnvironmentObject var profileStore: ProfileStore
    @EnvironmentObject var wardrobeStore: WardrobeStore
    @EnvironmentObject var appState: AppState
    
    @State private var name = ""
    @State private var age = ""
    @State private var style = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Welcome to WardrobeAI").font(.title)
                TextField("Name", text: $name).textFieldStyle(.roundedBorder)
                TextField("Age", text: $age).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                TextField("Preferred Style", text: $style).textFieldStyle(.roundedBorder)
                Button("Next") {
                    if let ageInt = Int(age) {
                        profileStore.profile = Profile(name: name, age: ageInt, preferredStyle: style)
                    }
                }.buttonStyle(.borderedProminent)
            }.padding()
        }
    }
}

struct WeatherInputView: View {
    @EnvironmentObject var appState: AppState
    let options = ["Cold", "Cool", "Warm", "Hot", "Rainy"]
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("What's the weather today?").font(.title2)
                ForEach(options, id: \.self) { option in
                    Button(option) { appState.currentWeather = option }
                        .buttonStyle(.borderedProminent)
                }
            }.padding()
        }
    }
}

struct ClosetView: View {
    @EnvironmentObject var wardrobeStore: WardrobeStore
    @State private var showPicker = false
    @State private var selectedImage: UIImage? = nil
    @State private var showTypePicker = false
    @State private var newItem: ClothingItem? = nil
    
    let clothingTypes = ["Shirt", "Pants", "Jacket", "Skirt", "Dress", "T-Shirt", "Shorts"]
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 16) {
                    ForEach(wardrobeStore.items) { item in
                        VStack {
                            if let uiImage = loadImage(path: item.imagePath) {
                                Image(uiImage: uiImage).resizable().scaledToFit().frame(height: 100).cornerRadius(8)
                            } else {
                                Rectangle().fill(Color.gray).frame(height: 100).cornerRadius(8)
                            }
                            Text(item.name).font(.caption)
                            Text(item.type).font(.caption2).foregroundColor(.gray)
                        }
                    }
                }.padding()
            }
            .navigationTitle("Closet")
            .toolbar { Button(action: { showPicker = true }) { Label("Add Item", systemImage: "plus") } }
            .sheet(isPresented: $showPicker) {
                ImagePicker(image: $selectedImage) { image in
                    guard let image = image else { return }
                    let path = saveImageToDocuments(image: image)
                    newItem = ClothingItem(name: "New Item", type: "Shirt", tags: ["casual"], imagePath: path, material: "Cotton")
                    showTypePicker = true
                    selectedImage = nil
                }
            }
            .actionSheet(isPresented: $showTypePicker) {
                ActionSheet(title: Text("Select Clothing Type"), buttons:
                                clothingTypes.map { type in
                    .default(Text(type)) {
                        if var item = newItem {
                            item.type = type
                            wardrobeStore.items.append(item)
                            newItem = nil
                        }
                    }
                } + [.cancel()])
            }
        }
    }
    
    func loadImage(path: String) -> UIImage? {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(path)
        return UIImage(contentsOfFile: url.path)
    }
    
    func saveImageToDocuments(image: UIImage) -> String {
        let filename = "\(UUID().uuidString).png"
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(filename)
        if let data = image.pngData() { try? data.write(to: url) }
        return filename
    }
}

struct DailyView: View {
    @EnvironmentObject var profileStore: ProfileStore
    @EnvironmentObject var wardrobeStore: WardrobeStore
    @EnvironmentObject var appState: AppState
    @State private var suggestedOutfits: [Outfit] = []
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Button("Generate Today's Outfits") {
                    suggestedOutfits = OutfitEngine.generateOutfits(profile: profileStore.profile, wardrobe: wardrobeStore.items, weather: appState.currentWeather)
                }
                .buttonStyle(.borderedProminent)
                
                if suggestedOutfits.isEmpty {
                    Spacer()
                    Text("Tap button to generate outfits!").foregroundColor(.gray)
                    Spacer()
                } else {
                    List(suggestedOutfits) { outfit in
                        NavigationLink(destination: OutfitDetailView(outfit: outfit)) {
                            VStack(alignment: .leading) {
                                Text(outfit.name)
                                Text("Style Score: \(outfit.styleScore) | Sustainability: \(outfit.sustainabilityScore)").font(.caption).foregroundColor(.green)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Daily Outfit")
            .padding()
        }
    }
}

struct OutfitDetailView: View {
    @EnvironmentObject var wardrobeStore: WardrobeStore
    var outfit: Outfit
    
    var body: some View {
        VStack(spacing: 16) {
            List(outfit.items) { item in
                HStack {
                    if let uiImage = loadImage(path: item.imagePath) {
                        Image(uiImage: uiImage).resizable().frame(width: 60, height: 60).cornerRadius(8)
                    } else { Rectangle().fill(Color.gray).frame(width: 60, height: 60) }
                    VStack(alignment: .leading) {
                        Text(item.name)
                        Text("Wears: \(item.wearCount)").font(.caption)
                        Text("Tags: \(item.tags.joined(separator: ", "))").font(.caption2).foregroundColor(.gray)
                    }
                }
            }
            Button("Wear This Today") {
                for item in outfit.items {
                    if let index = wardrobeStore.items.firstIndex(where: { $0.id == item.id }) {
                        wardrobeStore.items[index].wearCount += 1
                    }
                }
            }.buttonStyle(.borderedProminent)
        }.navigationTitle(outfit.name)
    }
    
    func loadImage(path: String) -> UIImage? {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(path)
        return UIImage(contentsOfFile: url.path)
    }
}

struct InsightsView: View {
    @EnvironmentObject var wardrobeStore: WardrobeStore
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Text("Insights").font(.title)
                if wardrobeStore.items.isEmpty { Text("Add items to see insights!") }
                else {
                    let mostWorn = wardrobeStore.items.max(by: { $0.wearCount < $1.wearCount })
                    let leastWorn = wardrobeStore.items.min(by: { $0.wearCount < $1.wearCount })
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Most Worn: \(mostWorn?.name ?? "-") (\(mostWorn?.wearCount ?? 0))")
                        Text("Least Worn: \(leastWorn?.name ?? "-") (\(leastWorn?.wearCount ?? 0))")
                        Text("Favorite Tags: TBD")
                    }
                }
                Spacer()
            }.padding()
        }
    }
}

// MARK: - App Entry

@main
struct WardrobeAIApp: App {
    @StateObject var profileStore = ProfileStore()
    @StateObject var wardrobeStore = WardrobeStore()
    @StateObject var appState = AppState()
    
    var body: some Scene {
        WindowGroup {
            if profileStore.profile == nil {
                OnboardingView()
                    .environmentObject(profileStore)
                    .environmentObject(wardrobeStore)
                    .environmentObject(appState)
            } else if appState.currentWeather == nil {
                WeatherInputView()
                    .environmentObject(profileStore)
                    .environmentObject(wardrobeStore)
                    .environmentObject(appState)
            } else {
                TabView {
                    ClosetView().tabItem { Label("Closet", systemImage: "rectangle.stack.fill") }
                    DailyView().tabItem { Label("Daily", systemImage: "calendar") }
                    InsightsView().tabItem { Label("Insights", systemImage: "chart.bar.fill") }
                }
                .environmentObject(profileStore)
                .environmentObject(wardrobeStore)
                .environmentObject(appState)
            }
        }
    }
}

