import SwiftUI
import MapKit
import CoreLocation
import Combine

// MARK: - 1. DESIGN SYSTEM
struct AppTheme {
    static let radius: CGFloat = 20
    static let sheetRadius: CGFloat = 30
    static let padding: CGFloat = 24
    
    // Shadows
    static let shadowColor = Color.black.opacity(0.12)
    static let shadowRadius: CGFloat = 16
    static let shadowY: CGFloat = 8
    
    // Materials & Colors
    static var glassMaterial: Material { .ultraThinMaterial }
    static var darkOverlay: Color { Color.black.opacity(0.75) }
    static var darkStroke: Color { Color.white.opacity(0.15) }
    static var textSecondaryDark: Color { Color.white.opacity(0.7) }
    
    // Brand Colors
    static let primaryBlue = Color.blue
    static let primaryGreen = Color.green
    static let primaryRed = Color.red
}

// MARK: - 2. APP STATE
enum AppState: Equatable {
    case home
    case navigating(ParkingSpot) // New Navigation Mode
    case paying(ParkingSpot)
    case parkedFull // Full screen timer
}

// MARK: - 3. DATA MODELS
struct ParkingSpot: Identifiable, Hashable, Equatable {
    let id: Int
    let name: String
    let address: String
    let timeLimit: String
    let hourlyRate: Double
    let type: String
    let distance: String
    let coordinates: [CLLocationCoordinate2D]
    let centerCoordinate: CLLocationCoordinate2D
    let color: Color
    
    // Navigation Logic
    var isFar: Bool // If true, show Directions first
    var tripStats: TripStats? // Data for the trip (e.g., 20 mins, 1.2 miles)
    
    var isFree: Bool { hourlyRate == 0 }
    
    var priceString: String {
        isFree ? "Free" : String(format: "$%.2f/hr", hourlyRate)
    }
    
    static func == (lhs: ParkingSpot, rhs: ParkingSpot) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct TripStats: Hashable {
    let arrivalTime: String
    let duration: String
    let distance: String
}

struct ParkingSession: Equatable {
    let spot: ParkingSpot
    var timeRemaining: TimeInterval
    var totalTime: TimeInterval
    
    static func == (lhs: ParkingSession, rhs: ParkingSession) -> Bool {
        return lhs.spot.id == rhs.spot.id
    }
}

// MARK: - 4. MOCK DATA
// We added a "Far" spot to test the navigation flow
let sampleSpots: [ParkingSpot] = [
    // 1. Nearby Paid
    ParkingSpot(
        id: 1, name: "Holloway Ave", address: "1600 Holloway Ave, San Francisco, CA",
        timeLimit: "2 hrs", hourlyRate: 2.00, type: "Paid parking", distance: "300ft away",
        coordinates: [
            CLLocationCoordinate2D(latitude: 37.72145, longitude: -122.4815),
            CLLocationCoordinate2D(latitude: 37.72142, longitude: -122.4790),
            CLLocationCoordinate2D(latitude: 37.72140, longitude: -122.4770)
        ],
        centerCoordinate: CLLocationCoordinate2D(latitude: 37.72142, longitude: -122.4790),
        color: .blue,
        isFar: false, tripStats: nil
    ),
    // 2. Nearby Free
    ParkingSpot(
        id: 2, name: "Varela Ave", address: "Parkmerced, San Francisco, CA",
        timeLimit: "1 hr", hourlyRate: 0.00, type: "Free parking", distance: "0.1mi away",
        coordinates: [
            CLLocationCoordinate2D(latitude: 37.7212, longitude: -122.4762),
            CLLocationCoordinate2D(latitude: 37.7200, longitude: -122.4761),
            CLLocationCoordinate2D(latitude: 37.7190, longitude: -122.4762)
        ],
        centerCoordinate: CLLocationCoordinate2D(latitude: 37.7200, longitude: -122.4761),
        color: .green,
        isFar: false, tripStats: nil
    ),
    // 3. FAR AWAY SPOT (For Search & Navigation Demo)
    ParkingSpot(
        id: 3, name: "Juniper Trail", address: "7485 Juniper Trail, Willow Creek, CA",
        timeLimit: "1 hr", hourlyRate: 35.00, type: "Paid parking", distance: "1.2 mi away",
        coordinates: [
            CLLocationCoordinate2D(latitude: 37.7185, longitude: -122.4810),
            CLLocationCoordinate2D(latitude: 37.7185, longitude: -122.4770)
        ],
        centerCoordinate: CLLocationCoordinate2D(latitude: 37.7185, longitude: -122.4790),
        color: .blue,
        isFar: true, // Triggers Navigation Flow
        tripStats: TripStats(arrivalTime: "9:45 AM", duration: "20 min", distance: "1.2 mi")
    )
]

// MARK: - 5. MAIN CONTENT VIEW
struct ContentView: View {
    @State private var appState: AppState = .home
    @State private var activeSession: ParkingSession? = nil
    
    // Track if user has arrived at a spot (unlocks slider)
    @State private var arrivedAtSpotID: Int? = nil
    
    @State private var position = MapCameraPosition.region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.7200, longitude: -122.4780),
            span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
        )
    )
    
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    var body: some View {
        ZStack {
            // LAYER 1: Home Map
            HomeMapView(
                appState: $appState,
                position: $position,
                activeSession: $activeSession,
                arrivedAtSpotID: $arrivedAtSpotID
            )
            
            // LAYER 2: Navigation Mode (Full Screen)
            if case .navigating(let spot) = appState {
                InAppNavigationView(spot: spot, onEndNavigation: {
                    // When navigation ends, we are "arrived"
                    arrivedAtSpotID = spot.id
                    appState = .home
                })
                .transition(.move(edge: .trailing))
                .zIndex(4)
            }
            
            // LAYER 3: Payment
            if case .paying(let spot) = appState {
                Color.black.opacity(0.4).ignoresSafeArea()
                    .onTapGesture { withAnimation { appState = .home } }
                    .transition(.opacity)
                
                VStack {
                    Spacer()
                    PaymentWidget(spot: spot, appState: $appState, activeSession: $activeSession)
                        .transition(.move(edge: .bottom))
                }
                .ignoresSafeArea()
                .zIndex(2)
            }
            
            // LAYER 4: Active Parked Full Screen
            if case .parkedFull = appState, let session = activeSession {
                ActiveParkingView(session: session, appState: $appState, activeSession: $activeSession)
                    .transition(.opacity)
                    .zIndex(3)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: appState)
        .onReceive(timer) { _ in
            if var session = activeSession {
                session.timeRemaining -= 1
                activeSession = session
            }
        }
    }
}

// MARK: - 6. HOME MAP VIEW
struct HomeMapView: View {
    @Binding var appState: AppState
    @Binding var position: MapCameraPosition
    @Binding var activeSession: ParkingSession?
    @Binding var arrivedAtSpotID: Int?
    
    @State private var isSearching = false
    @State private var searchText = ""
    @State private var selectedParkingID: Int?
    
    var selectedParking: ParkingSpot? {
        guard let id = selectedParkingID else { return nil }
        return sampleSpots.first(where: { $0.id == id })
    }

    var body: some View {
        ZStack(alignment: .top) {
            Map(position: $position, selection: $selectedParkingID) {
                Annotation("Me", coordinate: CLLocationCoordinate2D(latitude: 37.7205, longitude: -122.4775)) {
                    ZStack {
                        Circle().fill(Color.white).frame(width: 24, height: 24)
                        Circle().fill(Color.blue).frame(width: 18, height: 18)
                    }
                    .shadow(color: AppTheme.shadowColor, radius: 5, y: 2)
                }
                ForEach(sampleSpots) { spot in
                    MapPolyline(coordinates: spot.coordinates)
                        .stroke(spot.color, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                        .tag(spot.id)
                    
                    Annotation(spot.priceString, coordinate: spot.centerCoordinate) {
                        Text(spot.priceString)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 12)
                            .background(spot.isFree ? Color.green : Color.blue)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.white, lineWidth: 2))
                            .shadow(color: AppTheme.shadowColor, radius: 4, y: 2)
                            .onTapGesture { withAnimation { selectedParkingID = spot.id } }
                    }
                }
            }
            .mapStyle(.standard)
            .ignoresSafeArea()
            .onTapGesture {
                withAnimation {
                    if !isSearching { selectedParkingID = nil }
                    isSearching = false
                    UIApplication.shared.endEditing()
                }
            }

            // OVERLAYS
            VStack(spacing: 0) {
                // MINIMIZED TIMER WIDGET
                if let session = activeSession, appState == .home {
                    Button(action: { withAnimation { appState = .parkedFull } }) {
                        HStack(spacing: 12) {
                            Circle().fill(session.timeRemaining > 0 ? Color.green : Color.red)
                                .frame(width: 10, height: 10)
                                .shadow(color: .green.opacity(0.5), radius: 5)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Parking Active").font(.caption).bold().foregroundColor(.white)
                                Text(formatTime(session.timeRemaining)).font(.subheadline).monospacedDigit().foregroundColor(AppTheme.textSecondaryDark)
                            }
                            Spacer()
                            Image(systemName: "timer").font(.title3).foregroundColor(.white)
                        }
                        .padding(.horizontal, 20).padding(.vertical, 14)
                        .background(Material.regular).environment(\.colorScheme, .dark)
                        .clipShape(Capsule())
                        .shadow(color: Color.black.opacity(0.2), radius: 15, y: 5)
                        .padding(.top, 10).padding(.horizontal, 20)
                    }
                    .transition(.move(edge: .top))
                    
                } else {
                    // SEARCH BAR
                    if isSearching {
                        ExpandedSearchView(
                            isSearching: $isSearching,
                            searchText: $searchText,
                            onSelectSpot: { spot in
                                // Search Logic: Move Map & Select Spot
                                withAnimation {
                                    isSearching = false
                                    position = MapCameraPosition.region(MKCoordinateRegion(center: spot.centerCoordinate, span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)))
                                    selectedParkingID = spot.id
                                }
                            }
                        )
                        .transition(.move(edge: .top))
                        .zIndex(10)
                    } else {
                        FloatingSearchBar(isSearching: $isSearching)
                            .padding(.top, 10)
                            .transition(.opacity)
                    }
                }
                
                Spacer()
                
                // NEARBY LIST
                if !isSearching && selectedParking == nil && appState == .home {
                    VStack(alignment: .trailing, spacing: 16) {
                        Button(action: {}) {
                            ZStack {
                                Circle().fill(Color.green).frame(width: 56, height: 56)
                                Image(systemName: "p.circle.fill").resizable().frame(width: 30, height: 30).foregroundColor(.white)
                            }
                            .shadow(color: AppTheme.shadowColor, radius: 8, y: 4)
                        }
                        .padding(.trailing, AppTheme.padding)
                        
                        ParkingNearbyScrollView(spots: sampleSpots, selectedID: $selectedParkingID, isDark: false)
                    }
                    .padding(.bottom, 20)
                }
            }
            .ignoresSafeArea(edges: .bottom)

            // DETAIL SHEET
            if let parking = selectedParking {
                Color.black.opacity(0.2).ignoresSafeArea()
                    .onTapGesture { withAnimation { selectedParkingID = nil } }
                    .zIndex(1)
                
                VStack {
                    Spacer()
                    ParkingDetailSheet(
                        parking: parking,
                        hasArrived: arrivedAtSpotID == parking.id, // Check if we are physically there
                        onClose: { withAnimation { selectedParkingID = nil } },
                        onSlideComplete: {
                            withAnimation {
                                if parking.isFree {
                                    activeSession = ParkingSession(spot: parking, timeRemaining: 3600, totalTime: 3600)
                                    appState = .parkedFull
                                } else {
                                    appState = .paying(parking)
                                }
                            }
                        },
                        onDirectionsTapped: {
                            // Start Navigation
                            withAnimation {
                                appState = .navigating(parking)
                            }
                        }
                    )
                    .transition(.move(edge: .bottom))
                }
                .ignoresSafeArea().zIndex(2)
            }
        }
    }
    
    func formatTime(_ time: TimeInterval) -> String {
        let mins = Int(time) / 60
        let secs = Int(time) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}

// MARK: - 7. IN-APP NAVIGATION VIEW
struct InAppNavigationView: View {
    let spot: ParkingSpot
    let onEndNavigation: () -> Void
    
    var body: some View {
        ZStack(alignment: .top) {
            // Simulated Navigation Map (Gray/Standard style)
            Color(UIColor.systemGray6).ignoresSafeArea()
            
            // Map Representation
            Map(initialPosition: MapCameraPosition.camera(MapCamera(centerCoordinate: spot.centerCoordinate, distance: 1000, heading: 45, pitch: 60)))
                .mapStyle(.standard(elevation: .realistic))
                .ignoresSafeArea()
            
            VStack {
                // Top Banner: Directions
                HStack(spacing: 15) {
                    Image(systemName: "arrow.turn.up.right")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundColor(.white)
                    VStack(alignment: .leading) {
                        Text("Turn right in 500 ft").font(.title3).bold().foregroundColor(.white)
                        Text("onto Juniper Trail").font(.subheadline).foregroundColor(.white.opacity(0.8))
                    }
                    Spacer()
                }
                .padding()
                .background(Color.green) // Navigation Green
                .cornerRadius(15)
                .shadow(radius: 10)
                .padding(.horizontal)
                .padding(.top, 60)
                
                Spacer()
                
                // Bottom Banner: Stats & Exit
                VStack(spacing: 0) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("20 min").font(.title2).bold().foregroundColor(.green)
                            Text("1.2 mi • 9:45 AM").font(.subheadline).foregroundColor(.gray)
                        }
                        Spacer()
                        
                        // Simulate Arrival Button
                        Button(action: onEndNavigation) {
                            Text("End Route")
                                .font(.headline)
                                .foregroundColor(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(Color.red)
                                .cornerRadius(30)
                        }
                    }
                    .padding(AppTheme.padding)
                    .background(Color.white)
                    .cornerRadius(AppTheme.sheetRadius, corners: [.topLeft, .topRight])
                    .shadow(radius: 10)
                }
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

// MARK: - 8. REUSABLE COMPONENTS

struct ExpandedSearchView: View {
    @Binding var isSearching: Bool
    @Binding var searchText: String
    var onSelectSpot: (ParkingSpot) -> Void // Callback for selection
    
    // Filter sample spots to mimic search (Hardcoded for demo: ID 3 is the "search result")
    var results: [ParkingSpot] {
        return sampleSpots.filter { $0.id == 3 } // Only showing the "Far" spot for demo
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: { withAnimation { isSearching = false } }) {
                    Image(systemName: "chevron.left").padding(10).background(Color(.systemGray6)).clipShape(Circle())
                }.foregroundColor(.primary)
                Text("DONE Parking").font(.headline).bold()
                Spacer()
            }
            .padding().padding(.top, 40)
            
            HStack {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("Search for location", text: $searchText)
            }
            .padding().background(Color(.systemGray6)).cornerRadius(12).padding(.horizontal)
            
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(results) { spot in
                        Button(action: { onSelectSpot(spot) }) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(spot.name).font(.subheadline).bold().foregroundColor(.primary)
                                Text(spot.address).font(.caption).foregroundColor(.gray)
                            }
                        }
                        .padding(.horizontal)
                        Divider().padding(.leading)
                    }
                    // Fake history items
                    ForEach(["John Daly", "Green Forest Valley"], id: \.self) { item in
                         VStack(alignment: .leading, spacing: 4) {
                             Text(item).font(.subheadline).bold().foregroundColor(.primary)
                             Text("5 spots available").font(.caption).foregroundColor(.gray)
                         }.padding(.horizontal)
                         Divider().padding(.leading)
                    }
                }.padding(.top, 20)
            }
            Spacer()
        }.background(Color.white).ignoresSafeArea()
    }
}

struct ParkingDetailSheet: View {
    let parking: ParkingSpot
    let hasArrived: Bool // State to toggle between Directions and Slider
    let onClose: () -> Void
    let onSlideComplete: () -> Void
    let onDirectionsTapped: () -> Void
    
    @State private var showDetails: Bool = false
    
    // Logic: If spot is far AND we haven't arrived yet -> Show Directions
    var showNavigationMode: Bool {
        return parking.isFar && !hasArrived
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CenterHandle().padding(.top, 12)
            HStack { Spacer(); Button(action: onClose) { Image(systemName: "xmark.circle.fill").font(.title2).foregroundColor(.gray) } }
                .padding(.horizontal, AppTheme.padding)
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text(showNavigationMode ? "Destination" : "move car after").font(.caption).foregroundColor(.secondary)
                        
                        if showNavigationMode {
                            Text(parking.name).font(.system(size: 32, weight: .bold, design: .rounded))
                        } else {
                            Text(parking.timeLimit).font(.system(size: 56, weight: .heavy, design: .rounded))
                        }
                        
                        HStack {
                            Text(parking.type).foregroundColor(parking.isFree ? .green : .blue).bold()
                            Text("• \(parking.priceString)").foregroundColor(parking.isFree ? .green : .blue)
                        }
                    }.padding(.horizontal, AppTheme.padding)
                    
                    HStack { Image(systemName: "mappin.and.ellipse").foregroundColor(.gray); Text(parking.address).lineLimit(1) }
                        .padding(.horizontal, AppTheme.padding)
                    
                    Button(action: { withAnimation { showDetails.toggle() } }) {
                        HStack { Text(showDetails ? "Close Details" : "Parking Spot Details"); Image(systemName: showDetails ? "chevron.up" : "chevron.down") }
                            .padding(10).background(Color(.systemGray6)).cornerRadius(20).foregroundColor(.primary)
                    }.padding(.horizontal, AppTheme.padding)
                    
                    if showDetails {
                        VStack(spacing: 24) {
                            RoundedRectangle(cornerRadius: 16).fill(Color.green.opacity(0.1)).frame(height: 140)
                                .overlay(HStack { Text("Dog Play Area").font(.caption).foregroundColor(.green).padding(); Spacer(); Image(systemName: "map.fill").font(.largeTitle).foregroundColor(.white).padding() })
                            
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Rates & Hours").font(.headline)
                                ScheduleGridComplete(isFree: parking.isFree, isDark: false)
                            }
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Parking Policy & Safety").font(.headline)
                                HStack(spacing: 20) {
                                    PolicyIcon(icon: "lightbulb.fill", text: "Lit", isDark: false)
                                    PolicyIcon(icon: "video.fill", text: "CCTV", isDark: false)
                                    PolicyIcon(icon: "shield.fill", text: "Patrol", isDark: false)
                                }.padding().background(Color(.systemGray6)).cornerRadius(12)
                            }
                        }.padding(.horizontal, AppTheme.padding).transition(.opacity)
                    }
                    
                    // BOTTOM ACTION AREA
                    if showNavigationMode, let stats = parking.tripStats {
                        // NAVIGATION MODE
                        VStack(spacing: 20) {
                            // Trip Stats
                            HStack(spacing: 30) {
                                VStack {
                                    Text(stats.arrivalTime).font(.title3).bold()
                                    Text("arrival").font(.caption).foregroundColor(.gray)
                                }
                                VStack {
                                    Text(stats.duration).font(.title3).bold()
                                    Text("minutes").font(.caption).foregroundColor(.gray)
                                }
                                VStack {
                                    Text(stats.distance).font(.title3).bold()
                                    Text("miles").font(.caption).foregroundColor(.gray)
                                }
                            }
                            
                            // Directions Button
                            Button(action: onDirectionsTapped) {
                                Text("Directions")
                                    .font(.title3).bold()
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 56)
                                    .background(AppTheme.primaryBlue)
                                    .cornerRadius(16)
                                    .shadow(color: AppTheme.primaryBlue.opacity(0.3), radius: 10, y: 5)
                            }
                        }
                        .padding(.horizontal, AppTheme.padding)
                        .padding(.bottom, 40)
                        
                    } else {
                        // PARKING SLIDER MODE
                        SliderButton(onComplete: onSlideComplete)
                            .padding(.horizontal, AppTheme.padding).padding(.bottom, 40)
                    }
                }
            }
            .frame(maxHeight: showDetails ? 720 : 400)
        }
        .background(Color.white)
        .cornerRadius(AppTheme.sheetRadius, corners: [.topLeft, .topRight])
        .shadow(color: AppTheme.shadowColor, radius: 20)
    }
}

// MARK: - 9. PAYMENT WIDGET & OTHER HELPERS (Preserved from previous logic)

struct PaymentWidget: View {
    let spot: ParkingSpot
    @Binding var appState: AppState
    @Binding var activeSession: ParkingSession?
    @State private var selectedMinutes: Int = 60
    var totalPrice: Double { (Double(selectedMinutes) / 60.0) * spot.hourlyRate }
    var body: some View {
        VStack(spacing: 24) {
            CenterHandle()
            HStack { Text("Confirm Payment").font(.title2).bold(); Spacer(); Button(action: { withAnimation { appState = .home } }) { Image(systemName: "xmark.circle.fill").font(.title2).foregroundColor(Color(.systemGray3)) } }.padding(.horizontal, AppTheme.padding)
            Divider()
            HStack { VStack(alignment: .leading, spacing: 4) { Text("Parking Location").font(.caption).foregroundColor(.gray); Text(spot.address).font(.headline).lineLimit(1) }; Spacer(); Text(spot.priceString).font(.subheadline).bold().padding(8).background(Color.blue.opacity(0.1)).foregroundColor(.blue).cornerRadius(8) }.padding(.horizontal, AppTheme.padding)
            VStack(spacing: 16) { Text("Duration").font(.subheadline).foregroundColor(.gray); HStack(spacing: 32) { Button(action: { if selectedMinutes > 10 { selectedMinutes -= 10 } }) { Image(systemName: "minus.circle.fill").font(.system(size: 40)).foregroundColor(Color(.systemGray4)) }; VStack { Text("\(selectedMinutes)").font(.system(size: 54, weight: .bold, design: .rounded)); Text("minutes").font(.caption).bold().foregroundColor(.gray) }.frame(width: 120); Button(action: { if selectedMinutes < 240 { selectedMinutes += 10 } }) { Image(systemName: "plus.circle.fill").font(.system(size: 40)).foregroundColor(.black) } } }
            Divider()
            VStack(spacing: 16) { HStack { Text("Total").font(.headline); Spacer(); Text(String(format: "$%.2f", totalPrice)).font(.title).bold() }.padding(.horizontal, AppTheme.padding); Button(action: { withAnimation { let duration = TimeInterval(selectedMinutes * 60); activeSession = ParkingSession(spot: spot, timeRemaining: duration, totalTime: duration); appState = .parkedFull } }) { HStack(spacing: 6) { Text("Pay with").font(.system(size: 19, weight: .medium)); Image(systemName: "applelogo").font(.system(size: 24)).padding(.bottom, 4) }.foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 56).background(Color.black).cornerRadius(16).shadow(color: AppTheme.shadowColor, radius: 10, y: 5) }.padding(.horizontal, AppTheme.padding) }.padding(.bottom, 40); Spacer().frame(height: 10)
        }.background(Color.white).cornerRadius(AppTheme.sheetRadius, corners: [.topLeft, .topRight]).shadow(color: AppTheme.shadowColor, radius: 20, y: -5).edgesIgnoringSafeArea(.bottom)
    }
}

// (Includes ActiveParkingView, ScheduleGridComplete, etc. from previous code. Assumed to be present or copied from previous step to keep length manageable. If you need the full file again, I can provide it.)

// RE-ADDING THE MISSING COMPONENTS FOR COMPLETENESS:

struct ActiveParkingView: View {
    let session: ParkingSession
    @Binding var appState: AppState
    @Binding var activeSession: ParkingSession?
    @State private var showDetails = false
    var timeRemaining: TimeInterval { session.timeRemaining }
    var totalTime: TimeInterval { session.totalTime }
    var isOvertime: Bool { timeRemaining <= 0 }
    var hours: Int { Int(timeRemaining) / 3600 }
    var mins: Int { (Int(timeRemaining) % 3600) / 60 }
    var secs: Int { Int(timeRemaining) % 60 }
    
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark).ignoresSafeArea()
            AppTheme.darkOverlay.ignoresSafeArea()
            VStack(spacing: AppTheme.padding) {
                HStack { Button(action: { withAnimation { appState = .home } }) { HStack(spacing: 6) { Image(systemName: "chevron.left").bold(); Text("Back").fontWeight(.medium) }.font(.title3).foregroundColor(.white) }; Spacer(); Circle().fill(Color.white.opacity(0.1)).frame(width: 44, height: 44).overlay(Image(systemName: "person.fill").foregroundColor(.white)) }.padding(.horizontal, AppTheme.padding).padding(.top, 10)
                Button(action: { withAnimation { showDetails.toggle() } }) { HStack(spacing: 8) { Text(showDetails ? "Hide Details" : "Parking Spot Details").font(.headline).foregroundColor(.white); Image(systemName: showDetails ? "chevron.up" : "chevron.down").font(.subheadline).bold().foregroundColor(AppTheme.textSecondaryDark) }.padding(.vertical, 12).padding(.horizontal, 20).background(Color.white.opacity(0.08)).cornerRadius(24).overlay(RoundedRectangle(cornerRadius: 24).stroke(AppTheme.darkStroke, lineWidth: 1)) }
                if showDetails {
                    ScrollView { VStack(spacing: 24) { RoundedRectangle(cornerRadius: 16).fill(Color.green.opacity(0.15)).frame(height: 140).overlay(HStack { Text("Dog Play Area").font(.caption).bold().foregroundColor(.green).padding(); Spacer(); Image(systemName: "map.fill").font(.largeTitle).foregroundColor(.white).padding() }).overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1)); VStack(alignment: .leading, spacing: 12) { Text("Rates & Hours").font(.headline).foregroundColor(.white); ScheduleGridComplete(isFree: session.spot.isFree, isDark: true) }; VStack(alignment: .leading, spacing: 12) { Text("Parking Policy & Safety").font(.headline).foregroundColor(.white); HStack(spacing: 20) { PolicyIcon(icon: "lightbulb.fill", text: "Lit", isDark: true); PolicyIcon(icon: "video.fill", text: "CCTV", isDark: true); PolicyIcon(icon: "shield.fill", text: "Patrol", isDark: true) }.padding().background(Color.white.opacity(0.08)).cornerRadius(12) } }.padding(.horizontal, AppTheme.padding).transition(.scale.combined(with: .opacity)) }.frame(maxHeight: 300)
                } else {
                    Spacer()
                    VStack(spacing: 20) { Text("move car after").font(.title3).foregroundColor(AppTheme.textSecondaryDark); HStack(alignment: .firstTextBaseline, spacing: 4) { if isOvertime { Text("OVERTIME").font(.system(size: 60, weight: .black, design: .rounded)).foregroundColor(.red) } else { if hours > 0 { Text("\(hours)").font(.system(size: 90, weight: .bold, design: .rounded)).foregroundColor(.white); Text("hr").font(.largeTitle).foregroundColor(AppTheme.textSecondaryDark); Text("\(mins)").font(.system(size: 90, weight: .bold, design: .rounded)).foregroundColor(.white); Text("min").font(.largeTitle).foregroundColor(AppTheme.textSecondaryDark) } else { Text("\(mins)").font(.system(size: 100, weight: .bold, design: .rounded)).foregroundColor(.white); Text("min").font(.largeTitle).foregroundColor(AppTheme.textSecondaryDark) } } }.lineLimit(1).minimumScaleFactor(0.5); GeometryReader { geo in ZStack(alignment: .leading) { Capsule().fill(Color.white.opacity(0.15)).frame(height: 16); Capsule().fill(isOvertime ? Color.red : Color.green).frame(width: isOvertime ? geo.size.width : geo.size.width * CGFloat(timeRemaining / totalTime), height: 16).animation(.linear, value: timeRemaining) } }.frame(height: 16).padding(.horizontal, 20); if !isOvertime { Text("Ends at \(Date().addingTimeInterval(timeRemaining).formatted(date: .omitted, time: .shortened))").font(.headline).foregroundColor(AppTheme.textSecondaryDark) } }.padding(.vertical, 20)
                    Spacer()
                }
                HStack(spacing: 16) { Map(initialPosition: MapCameraPosition.region(MKCoordinateRegion(center: session.spot.centerCoordinate, span: MKCoordinateSpan(latitudeDelta: 0.002, longitudeDelta: 0.002)))) { Annotation("", coordinate: session.spot.centerCoordinate) { Circle().fill(Color.blue).frame(width: 16).overlay(Circle().stroke(Color.white, lineWidth: 2)) } }.disabled(true).frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.darkStroke, lineWidth: 1)); VStack(alignment: .leading, spacing: 6) { Text(session.spot.address).font(.headline).bold().foregroundColor(.white).lineLimit(1); HStack(spacing: 6) { Image(systemName: "figure.walk").foregroundColor(AppTheme.textSecondaryDark); Text("15 min walk").foregroundColor(AppTheme.textSecondaryDark); Text("•").foregroundColor(AppTheme.textSecondaryDark); Text("Find Car").foregroundColor(.blue).bold() }.font(.subheadline) }; Spacer(); Image(systemName: "arrow.triangle.turn.up.right.circle.fill").font(.system(size: 36)).foregroundColor(.blue) }.padding(16).background(Color.white.opacity(0.08)).cornerRadius(24).overlay(RoundedRectangle(cornerRadius: 24).stroke(AppTheme.darkStroke, lineWidth: 1)).padding(.horizontal, AppTheme.padding)
                HStack(spacing: 16) { if !session.spot.isFree { Button(action: { var newSession = session; newSession.totalTime += 900; newSession.timeRemaining += 900; activeSession = newSession }) { Text("Repay").font(.headline).foregroundColor(.black).frame(maxWidth: .infinity).padding().background(Color.white).cornerRadius(18) } }; Button(action: { withAnimation { activeSession = nil; appState = .home } }) { Text("End Parking").font(.headline).foregroundColor(.white).frame(maxWidth: .infinity).padding().background(Color.red).cornerRadius(18) } }.padding(.horizontal, AppTheme.padding)
                VStack(alignment: .leading, spacing: 12) { Text("Nearby Parking Options").font(.subheadline).foregroundColor(AppTheme.textSecondaryDark).padding(.leading, AppTheme.padding); ParkingNearbyScrollView(spots: sampleSpots, selectedID: .constant(nil), isDark: true) }.padding(.bottom, 20)
            }
        }
    }
}

struct ScheduleGridComplete: View {
    var isFree: Bool
    var isDark: Bool
    let days = ["M", "T", "W", "T", "F", "S", "S"]
    var textColor: Color { isDark ? .white : .secondary }
    var bg: Color { isDark ? Color.white.opacity(0.08) : Color.white }
    var stroke: Color { isDark ? AppTheme.darkStroke : Color.gray.opacity(0.2) }
    var body: some View { VStack(alignment: .leading) { HStack { Spacer().frame(width: 40); ForEach(days, id: \.self) { day in Text(day).font(.caption2).bold().frame(maxWidth: .infinity).foregroundColor(textColor) } }; HStack(alignment: .top, spacing: 10) { VStack(alignment: .trailing, spacing: 18) { Text("8 AM"); Text("12 PM"); Text("4 PM") }.font(.caption2).foregroundColor(textColor).frame(width: 35); VStack(spacing: 2) { ForEach(0..<3) { _ in HStack(spacing: 2) { ForEach(0..<7) { _ in Rectangle().fill(isFree ? Color.green.opacity(0.3) : Color.blue.opacity(0.3)).frame(height: 35).cornerRadius(4) } } } } } }.padding().background(bg).cornerRadius(12).overlay(RoundedRectangle(cornerRadius: 12).stroke(stroke, lineWidth: 1)) }
}

struct PolicyIcon: View {
    let icon: String, text: String
    var isDark: Bool
    var body: some View { VStack { Image(systemName: icon).font(.title2).foregroundColor(.blue); Text(text).font(.caption2).foregroundColor(isDark ? .white.opacity(0.7) : .secondary) }.frame(maxWidth: .infinity) }
}

struct SliderButton: View {
    var onComplete: (() -> Void)?
    @State private var offset: CGFloat = 0
    @State private var didComplete = false
    var body: some View { GeometryReader { geo in ZStack(alignment: .leading) { RoundedRectangle(cornerRadius: 32).fill(Color(.systemGray6)); Text("Slide to start parking").font(.body.weight(.medium)).foregroundColor(.secondary).frame(maxWidth: .infinity); Circle().fill(Color.black).frame(width: 52, height: 52).overlay(Image(systemName: "chevron.right").foregroundColor(.white).bold()).padding(4).offset(x: offset).gesture(DragGesture().onChanged { val in if !didComplete { let max = geo.size.width - 60; if val.translation.width > 0 && val.translation.width < max { offset = val.translation.width } } }.onEnded { val in let max = geo.size.width - 60; if val.translation.width > max - 20 { withAnimation { offset = max; didComplete = true }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { onComplete?(); offset = 0; didComplete = false } } else { withAnimation { offset = 0 } } }) } }.frame(height: 60) }
}

struct CenterHandle: View { var body: some View { HStack { Spacer(); Capsule().fill(Color.gray.opacity(0.3)).frame(width: 36, height: 5); Spacer() }.padding(.vertical, 8) } }
struct FloatingSearchBar: View {
    @Binding var isSearching: Bool
    var body: some View { HStack { Image(systemName: "magnifyingglass").foregroundColor(.secondary); Text("Search for location").foregroundColor(.secondary); Spacer(); Image(systemName: "slider.horizontal.3").foregroundColor(.secondary); Circle().fill(Color.gray.opacity(0.2)).frame(width: 32, height: 32).overlay(Image(systemName: "person.fill").font(.caption).foregroundColor(.gray)) }.padding().background(AppTheme.glassMaterial).cornerRadius(30).shadow(color: AppTheme.shadowColor, radius: AppTheme.shadowRadius, y: AppTheme.shadowY).padding(.horizontal, AppTheme.padding).onTapGesture { withAnimation { isSearching = true } } }
}
struct ParkingNearbyScrollView: View {
    let spots: [ParkingSpot]
    @Binding var selectedID: Int?
    var isDark: Bool
    var body: some View { VStack(alignment: .leading, spacing: 0) { if !isDark { CenterHandle(); Text("Parking Nearby").font(.headline).padding(.horizontal, AppTheme.padding).padding(.top, 4) }; ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 16) { ForEach(spots) { spot in VStack(alignment: .leading, spacing: 6) { Text("move car after").font(.caption).foregroundColor(isDark ? AppTheme.textSecondaryDark : .secondary); Text(spot.timeLimit).font(.title).bold().foregroundColor(isDark ? .white : .black); Text(spot.priceString).foregroundColor(spot.isFree ? .green : .blue).bold(); HStack { Image(systemName: "mappin"); Text(spot.distance) }.font(.caption).foregroundColor(isDark ? AppTheme.textSecondaryDark : .gray) }.padding().frame(width: 170, height: 140).background(isDark ? Color.white.opacity(0.1) : Color.white).cornerRadius(AppTheme.radius).overlay(RoundedRectangle(cornerRadius: AppTheme.radius).stroke(isDark ? AppTheme.darkStroke : Color.clear, lineWidth: 1)).shadow(color: isDark ? .clear : AppTheme.shadowColor, radius: 8, y: 4).onTapGesture { if !isDark { withAnimation { selectedID = spot.id } } } } }.padding(.horizontal, AppTheme.padding).padding(.bottom, isDark ? 0 : 30).padding(.top, 16) } }.background(isDark ? Color.clear : Color.white).cornerRadius(AppTheme.sheetRadius, corners: [.topLeft, .topRight]).shadow(color: isDark ? .clear : AppTheme.shadowColor, radius: 5) }
}
extension UIApplication { func endEditing() { sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
extension View { func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View { clipShape(RoundedCorner(radius: radius, corners: corners)) } }
struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity, corners: UIRectCorner = .allCorners
    func path(in rect: CGRect) -> Path { let path = UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius)); return Path(path.cgPath) }
}

#Preview { ContentView() }
