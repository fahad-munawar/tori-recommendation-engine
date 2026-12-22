//
//  CategoryManager.swift
//  tori
//
//  Created by Fahad Munawar on 5/15/24.
//

import Foundation
import SwiftUI
import SwiftData

enum yelpCategories: String, CaseIterable{
    
    case food = "Food"
    case activeLife = "Active"
    case arts = "Leisure"
    case beauty = "Relax"
    case nightLife = "Night"
    case localFlavor = "Local"
    
    /// The Yelp category that contains everything in this mood. Used to widen a search
    /// without leaving the mood.
    var broadAlias: String {
        switch self {
        case .food: "restaurants"
        case .activeLife: "active"
        case .arts: "arts"
        case .beauty: "beautysvc"
        case .nightLife: "nightlife"
        case .localFlavor: "localflavor"
        }
    }
    
    var background: Color {
        switch self {
        default:
                .gray
        }
    }
    
    var icon: String {
        switch self {
        case .activeLife:
            "figure.cooldown"
        case .arts:
            "pencil.and.scribble"
        case .beauty:
            "bubbles.and.sparkles.fill"
        case .food:
            "fork.knife"
        case .nightLife:
            "music.quarternote.3"
        default:
            "figure"
        }
    }
}

@Model
class YelpCategory {
    var name: String
    var subCategories: [SubCategory] = []
    
    init(name: String, subCategories: [SubCategory]) {
        self.name = name
        self.subCategories = subCategories
    }
}

@Model
class SubCategory {
    var title: String
    var alias: String
    var count: Int
    
    init(title: String, alias: String, count: Int = 0) {
        self.title = title
        self.alias = alias
        self.count = count
    }
}

/// Like counts written by older versions of the app. New installs leave this empty:
/// `PreferenceStore` imports any old counts once and `CategoryCatalog` holds the category list.
/// The model stays because existing profiles on disk refer to it.
@Model
class CategoryManager: ObservableObject {
    
    var categories: [YelpCategory]
    
    init(categories: [YelpCategory] = []) {
        self.categories = categories
    }
}

/// The categories Tori knows about. Aliases are Yelp's own identifiers, not derived from titles.
enum CategoryCatalog {
    
    struct Entry: Hashable {
        let alias: String
        let title: String
        /// False when Yelp doesn't offer the category in the US, so random Discover skips it.
        let isWidelyAvailable: Bool
    }
    
    /// Never fetched, shown or learned from.
    static let adult: Set<String> = [
        "adultentertainment", "stripclubs", "stripteasedancers", "eroticmassage", "nudist"
    ]
    
    /// Places whose main draw is alcohol. Hidden from people who don't drink.
    static let alcohol: Set<String> = [
        "absinthebars", "barcrawl", "bars", "beachbars", "beer_and_wine", "beerbar", "beergarden",
        "beergardens", "beerhall", "beertours", "breweries", "brewpubs", "champagne_bars", "cideries",
        "cigarbars", "clubcrawl", "cocktailbars", "distilleries", "divebars", "drivethrubars", "gaybars",
        "gastropubs", "gluhwein", "hotel_bar", "irish_pubs", "island_pub", "lounges", "meaderies",
        "pubs", "pulquerias", "sakebars", "speakeasies", "sportsbars", "tikibars", "vermouthbars",
        "whiskeybars", "wine_bars", "wineries", "winetastingroom", "winetours"
    ]
    
    /// Hidden from people who don't smoke.
    static let smoking: Set<String> = [
        "cigarbars", "hookah_bars", "tabac", "tobaccoshops", "vapeshops", "headshops"
    ]
    
    static func entries(for mood: yelpCategories) -> [Entry] { byMood[mood] ?? [] }
    
    static func aliases(for mood: yelpCategories) -> Set<String> { aliasesByMood[mood] ?? [] }
    
    static func alias(forTitle title: String) -> String? { aliasByTitle[title.lowercased()] }
    
    private static let byMood: [yelpCategories: [Entry]] = [
        .activeLife: parse(active), .nightLife: parse(night), .food: parse(food),
        .beauty: parse(relax), .arts: parse(leisure), .localFlavor: parse(local)
    ]
    
    private static let aliasesByMood = byMood.mapValues { Set($0.map(\.alias)) }
    
    private static let aliasByTitle: [String: String] = Dictionary(
        byMood.values.joined().map { ($0.title.lowercased(), $0.alias) },
        uniquingKeysWith: { first, _ in first }
    )
    
    /// One entry per line: `alias|Title`, with a trailing `|*` when it isn't offered in the US.
    private static func parse(_ table: String) -> [Entry] {
        table.split(separator: "\n").map { line in
            let parts = line.split(separator: "|")
            return Entry(alias: String(parts[0]), title: String(parts[1]), isWidelyAvailable: parts.count == 2)
        }
    }
    
    private static let active = """
    airsoft|Airsoft
    amateursportsteams|Amateur Sports Teams
    amusementparks|Amusement Parks
    aquariums|Aquariums
    archery|Archery
    atvrentals|ATV Rentals/Tours
    axethrowing|Axe Throwing
    badminton|Badminton
    baseballfields|Baseball Fields
    basketballcourts|Basketball Courts
    bathing_area|Bathing Area|*
    battingcages|Batting Cages
    beachequipmentrental|Beach Equipment Rentals
    beachvolleyball|Beach Volleyball|*
    beaches|Beaches
    bicyclepaths|Bicycle Paths|*
    bikeparking|Bike Parking
    bikerentals|Bike Rentals
    boating|Boating
    bobsledding|Bobsledding
    bocceball|Bocce Ball
    bowling|Bowling
    bubblesoccer|Bubble Soccer
    bungeejumping|Bungee Jumping
    canyoneering|Canyoneering
    carousels|Carousels
    challengecourses|Challenge Courses
    climbing|Climbing
    cyclingclasses|Cycling Classes
    dartarenas|Dart Arenas
    discgolf|Disc Golf
    diving|Diving
    freediving|Free Diving
    scuba|Scuba Diving
    escapegames|Escape Games
    fencing|Fencing Clubs
    fishing|Fishing
    fitness|Fitness & Instruction
    aerialfitness|Aerial Fitness
    barreclasses|Barre Classes
    boxing|Boxing
    cardioclasses|Cardio Classes
    dancestudio|Dance Studios
    golflessons|Golf Lessons
    gyms|Gyms
    circuittraininggyms|Circuit Training Gyms
    intervaltraininggyms|Interval Training Gyms
    martialarts|Martial Arts
    brazilianjiujitsu|Brazilian Jiu-jitsu
    chinesemartialarts|Chinese Martial Arts
    karate|Karate
    kickboxing|Kickboxing
    muaythai|Muay Thai
    taekwondo|Taekwondo
    meditationcenters|Meditation Centers
    pilates|Pilates
    qigong|Qi Gong
    selfdefenseclasses|Self-defense Classes
    swimminglessons|Swimming Lessons/Schools
    taichi|Tai Chi
    healthtrainers|Trainers
    yoga|Yoga
    flyboarding|Flyboarding
    gliding|Gliding|*
    gokarts|Go Karts
    golf|Golf
    gun_ranges|Gun/Rifle Ranges
    gymnastics|Gymnastics
    handball|Handball|*
    hanggliding|Hang Gliding
    hiking|Hiking
    horseracing|Horse Racing
    horsebackriding|Horseback Riding
    hot_air_balloons|Hot Air Balloons
    indoor_playcenter|Indoor Playcentre
    jetskis|Jet Skis
    kids_activities|Kids Activities
    kiteboarding|Kiteboarding
    lakes|Lakes
    lasertag|Laser Tag
    lawn_bowling|Lawn Bowling|*
    mini_golf|Mini Golf
    mountainbiking|Mountain Biking
    paddleboarding|Paddleboarding
    paintball|Paintball
    paragliding|Paragliding
    parasailing|Parasailing
    parks|Parks
    dog_parks|Dog Parks
    skate_parks|Skate Parks
    pickleball|Pickleball
    playgrounds|Playgrounds
    publicplazas|Public Plazas|*
    races|Races & Competitions
    racingexperience|Racing Experience
    rafting|Rafting/Kayaking
    recreation|Recreation Centers
    rock_climbing|Rock Climbing
    sailing|Sailing
    scavengerhunts|Scavenger Hunts
    scooterrentals|Scooter Rentals
    seniorcenters|Senior Centers
    skatingrinks|Skating Rinks
    skiing|Skiing|*
    skydiving|Skydiving
    sledding|Sledding
    snorkeling|Snorkeling
    football|Soccer
    sport_equipment_hire|Sport Equipment Hire|*
    sports_clubs|Sports Clubs
    squash|Squash
    summer_camps|Summer Camps
    surflifesaving|Surf Lifesaving|*
    surfing|Surfing
    swimmingpools|Swimming Pools
    tennis|Tennis
    trampoline|Trampoline Parks
    tubing|Tubing
    volleyball|Volleyball|*
    waterparks|Water Parks
    wildlifehunting|Wildlife Hunting Ranges
    zipline|Ziplining
    zoos|Zoos
    pettingzoos|Petting Zoos
    zorbing|Zorbing
    """
    
    private static let night = """
    barcrawl|Bar Crawl
    bars|Bars
    airportlounges|Airport Lounges
    beerbar|Beer Bar
    champagne_bars|Champagne Bars
    cigarbars|Cigar Bars
    cocktailbars|Cocktail Bars
    divebars|Dive Bars
    drivethrubars|Drive-Thru Bars
    gaybars|Gay Bars
    hookah_bars|Hookah Bars
    irish_pubs|Irish Pub
    lounges|Lounges
    pubs|Pubs
    speakeasies|Speakeasies
    sportsbars|Sports Bars
    tikibars|Tiki Bars
    vermouthbars|Vermouth Bars
    whiskeybars|Whiskey Bars
    wine_bars|Wine Bars
    beergardens|Beer Gardens
    clubcrawl|Club Crawl
    comedyclubs|Comedy Clubs
    countrydancehalls|Country Dance Halls
    danceclubs|Dance Clubs
    jazzandblues|Jazz & Blues
    karaoke|Karaoke
    musicvenues|Music Venues
    pianobars|Piano Bars
    poolhalls|Pool Halls
    """
    
    private static let food = """
    afghani|Afghan
    african|African
    senegalese|Senegalese
    southafrican|South African
    newamerican|American (New)
    tradamerican|American (Traditional)
    andalusian|Andalusian|*
    arabian|Arabian
    arabpizza|Arab Pizza|*
    argentine|Argentine
    armenian|Armenian
    asianfusion|Asian Fusion
    asturian|Asturian|*
    australian|Australian
    austrian|Austrian
    baguettes|Baguettes|*
    bangladeshi|Bangladeshi
    bbq|Barbeque
    basque|Basque
    bavarian|Bavarian|*
    beergarden|Beer Garden|*
    beerhall|Beer Hall|*
    beisl|Beisl|*
    belgian|Belgian
    flemish|Flemish|*
    bistros|Bistros|*
    blacksea|Black Sea|*
    brasseries|Brasseries
    brazilian|Brazilian
    brazilianempanadas|Brazilian Empanadas|*
    centralbrazilian|Central Brazilian|*
    northeasternbrazilian|Northeastern Brazilian|*
    northernbrazilian|Northern Brazilian|*
    rodizios|Rodizios|*
    breakfast_brunch|Breakfast & Brunch
    pancakes|Pancakes
    british|British
    buffets|Buffets
    bulgarian|Bulgarian
    burgers|Burgers
    burmese|Burmese
    cafes|Cafes
    themedcafes|Themed Cafes
    cafeteria|Cafeteria
    cajun|Cajun/Creole
    cambodian|Cambodian
    newcanadian|Canadian (New)|*
    canteen|Canteen|*
    caribbean|Caribbean
    dominican|Dominican
    haitian|Haitian
    puertorican|Puerto Rican
    trinidadian|Trinidadian
    catalan|Catalan
    cheesesteaks|Cheesesteaks
    chickenshop|Chicken Shop
    chicken_wings|Chicken Wings
    chilean|Chilean|*
    chinese|Chinese
    cantonese|Cantonese
    congee|Congee|*
    dimsum|Dim Sum
    fuzhou|Fuzhou|*
    hainan|Hainan
    hakka|Hakka|*
    henghwa|Henghwa|*
    hokkien|Hokkien|*
    hunan|Hunan|*
    pekinese|Pekinese|*
    shanghainese|Shanghainese
    szechuan|Szechuan
    teochew|Teochew|*
    comfortfood|Comfort Food
    corsican|Corsican|*
    creperies|Creperies
    cuban|Cuban
    currysausage|Curry Sausage|*
    cypriot|Cypriot|*
    czech|Czech
    czechslovakian|Czech/Slovakian|*
    danish|Danish|*
    delis|Delis
    diners|Diners
    dinnertheater|Dinner Theater
    dumplings|Dumplings|*
    eastern_european|Eastern European|*
    eritrean|Eritrean
    ethiopian|Ethiopian
    hotdogs|Fast Food
    filipino|Filipino
    fischbroetchen|Fischbroetchen|*
    fishnchips|Fish & Chips
    flatbread|Flatbread|*
    fondue|Fondue
    food_court|Food Court
    foodstands|Food Stands
    freiduria|Freiduria|*
    french|French
    alsatian|Alsatian|*
    auvergnat|Auvergnat|*
    berrichon|Berrichon|*
    bourguignon|Bourguignon|*
    mauritius|Mauritius
    nicois|Nicoise|*
    provencal|Provencal|*
    sud_ouest|French Southwest|*
    galician|Galician|*
    gamemeat|Game Meat
    gastropubs|Gastropubs
    georgian|Georgian
    german|German
    baden|Baden|*
    easterngerman|Eastern German|*
    franconian|Franconian|*
    hessian|Hessian|*
    northerngerman|Northern German|*
    palatine|Palatine|*
    rhinelandian|Rhinelandian|*
    giblets|Giblets|*
    gluten_free|Gluten-Free
    greek|Greek
    guamanian|Guamanian
    halal|Halal
    hawaiian|Hawaiian
    heuriger|Heuriger|*
    himalayan|Himalayan/Nepalese
    honduran|Honduran
    hkcafe|Hong Kong Style Cafe
    hotdog|Hot Dogs
    hotpot|Hot Pot
    hungarian|Hungarian
    iberian|Iberian
    indpak|Indian
    indonesian|Indonesian
    international|International|*
    irish|Irish
    island_pub|Island Pub|*
    israeli|Israeli|*
    italian|Italian
    abruzzese|Abruzzese|*
    altoatesine|Altoatesine|*
    apulian|Apulian|*
    calabrian|Calabrian
    cucinacampana|Cucina Campana|*
    emilian|Emilian|*
    friulan|Friulan|*
    ligurian|Ligurian|*
    lumbard|Lumbard|*
    napoletana|Napoletana|*
    piemonte|Piemonte|*
    roman|Roman|*
    sardinian|Sardinian
    sicilian|Sicilian
    tuscan|Tuscan
    venetian|Venetian|*
    japanese|Japanese
    blowfish|Blowfish|*
    conveyorsushi|Conveyor Belt Sushi
    donburi|Donburi|*
    gyudon|Gyudon|*
    oyakodon|Oyakodon|*
    handrolls|Hand Rolls|*
    horumon|Horumon|*
    izakaya|Izakaya
    japacurry|Japanese Curry
    kaiseki|Kaiseki|*
    kushikatsu|Kushikatsu|*
    oden|Oden|*
    okinawan|Okinawan|*
    okonomiyaki|Okonomiyaki|*
    onigiri|Onigiri|*
    ramen|Ramen
    robatayaki|Robatayaki|*
    soba|Soba|*
    sukiyaki|Sukiyaki|*
    takoyaki|Takoyaki|*
    tempura|Tempura|*
    teppanyaki|Teppanyaki
    tonkatsu|Tonkatsu|*
    udon|Udon|*
    unagi|Unagi|*
    westernjapanese|Western Style Japanese Food|*
    yakiniku|Yakiniku|*
    yakitori|Yakitori|*
    jewish|Jewish|*
    kebab|Kebab
    kopitiam|Kopitiam|*
    korean|Korean
    kosher|Kosher
    kurdish|Kurdish|*
    laos|Laos|*
    laotian|Laotian
    latin|Latin American
    colombian|Colombian
    salvadoran|Salvadoran
    venezuelan|Venezuelan
    raw_food|Live/Raw Food
    lyonnais|Lyonnais|*
    malaysian|Malaysian
    mamak|Mamak|*
    nyonya|Nyonya|*
    meatballs|Meatballs|*
    mediterranean|Mediterranean
    falafel|Falafel
    mexican|Mexican
    easternmexican|Eastern Mexican|*
    jaliscan|Jaliscan|*
    northernmexican|Northern Mexican|*
    oaxacan|Oaxacan|*
    pueblan|Pueblan|*
    tacos|Tacos
    tamales|Tamales|*
    yucatan|Yucatan|*
    mideastern|Middle Eastern
    egyptian|Egyptian
    lebanese|Lebanese
    milkbars|Milk Bars|*
    modern_australian|Modern Australian|*
    modern_european|Modern European
    mongolian|Mongolian
    moroccan|Moroccan
    newmexican|New Mexican Cuisine
    newzealand|New Zealand|*
    nicaraguan|Nicaraguan
    nightfood|Night Food|*
    nikkei|Nikkei|*
    noodles|Noodles
    norcinerie|Norcinerie|*
    opensandwiches|Open Sandwiches|*
    oriental|Oriental|*
    pakistani|Pakistani
    panasian|Pan Asian
    eltern_cafes|Parent Cafes|*
    parma|Parma|*
    peruvian|Peruvian
    pfcomercial|PF/Comercial|*
    pita|Pita|*
    pizza|Pizza
    polish|Polish
    pierogis|Pierogis|*
    polynesian|Polynesian
    popuprestaurants|Pop-Up Restaurants
    portuguese|Portuguese
    alentejo|Alentejo|*
    algarve|Algarve|*
    azores|Azores|*
    beira|Beira|*
    fado_houses|Fado Houses|*
    madeira|Madeira|*
    minho|Minho|*
    ribatejo|Ribatejo|*
    tras_os_montes|Tras-os-Montes|*
    potatoes|Potatoes|*
    poutineries|Poutineries
    pubfood|Pub Food|*
    riceshop|Rice|*
    romanian|Romanian|*
    rotisserie_chicken|Rotisserie Chicken|*
    russian|Russian
    salad|Salad
    sandwiches|Sandwiches
    scandinavian|Scandinavian
    schnitzel|Schnitzel|*
    scottish|Scottish
    seafood|Seafood
    serbocroatian|Serbo Croatian|*
    signature_cuisine|Signature Cuisine|*
    singaporean|Singaporean
    slovakian|Slovakian
    somali|Somali
    soulfood|Soul Food
    soup|Soup
    southern|Southern
    spanish|Spanish
    arroceria_paella|Arroceria/Paella|*
    srilankan|Sri Lankan
    steak|Steakhouses
    supperclubs|Supper Clubs
    sushi|Sushi Bars
    swabian|Swabian|*
    swedish|Swedish|*
    swissfood|Swiss Food|*
    syrian|Syrian
    tabernas|Tabernas|*
    taiwanese|Taiwanese
    tapas|Tapas Bars
    tapasmallplates|Tapas/Small Plates
    tavolacalda|Tavola Calda|*
    tex-mex|Tex-Mex
    thai|Thai
    norwegian|Traditional Norwegian|*
    traditional_swedish|Traditional Swedish|*
    trattorie|Trattorie|*
    turkish|Turkish
    cheekufta|Chee Kufta|*
    gozleme|Gozleme|*
    homemadefood|Homemade Food|*
    lahmacun|Lahmacun|*
    ottomancuisine|Ottoman Cuisine|*
    turkishravioli|Turkish Ravioli|*
    ukrainian|Ukrainian
    uzbek|Uzbek
    vegan|Vegan
    vegetarian|Vegetarian
    venison|Venison|*
    vietnamese|Vietnamese
    waffles|Waffles
    wok|Wok|*
    wraps|Wraps
    yugoslav|Yugoslav|*
    acaibowls|Acai Bowls
    backshop|Backshop|*
    bagels|Bagels
    bakeries|Bakeries
    beer_and_wine|Beer, Wine & Spirits
    bento|Bento|*
    beverage_stores|Beverage Store
    breweries|Breweries
    brewpubs|Brewpubs
    bubbletea|Bubble Tea
    butcher|Butcher
    chimneycakes|Chimney Cakes
    churros|Churros|*
    cideries|Cideries
    coffee|Coffee & Tea
    coffeeteasupplies|Coffee & Tea Supplies|*
    coffeeroasteries|Coffee Roasteries
    convenience|Convenience Stores
    csa|CSA
    cupcakes|Cupcakes
    customcakes|Custom Cakes
    delicatessen|Delicatessen|*
    desserts|Desserts
    distilleries|Distilleries
    diyfood|Do-It-Yourself Food
    donairs|Donairs|*
    donuts|Donuts
    empanadas|Empanadas
    ethicgrocery|Ethical Grocery|*
    farmersmarket|Farmers Market
    fishmonger|Fishmonger|*
    fooddeliveryservices|Food Delivery Services
    foodtrucks|Food Trucks
    friterie|Friterie|*
    gelato|Gelato
    grocery|Grocery
    hawkercentre|Hawker Centre|*
    honey|Honey
    icecream|Ice Cream & Frozen Yogurt
    importedfood|Imported Food
    intlgrocery|International Grocery
    internetcafe|Internet Cafes
    jpsweets|Japanese Sweets|*
    taiyaki|Taiyaki|*
    juicebars|Juice Bars & Smoothies
    kiosk|Kiosk|*
    kombucha|Kombucha
    meaderies|Meaderies
    milkshakebars|Milkshake Bars|*
    gluhwein|Mulled Wine|*
    nasilemak|Nasi Lemak|*
    organic_stores|Organic Stores
    panzerotti|Panzerotti|*
    cakeshop|Patisserie/Cake Shop
    piadina|Piadina
    poke|Poke
    pretzels|Pretzels
    salumerie|Salumerie|*
    shavedice|Shaved Ice
    shavedsnow|Shaved Snow
    smokehouse|Smokehouse
    gourmet|Specialty Food
    candy|Candy Stores
    cheese|Cheese Shops
    chocolate|Chocolatiers & Shops
    dagashi|Dagashi|*
    driedfruit|Dried Fruit|*
    frozenfood|Frozen Food|*
    markets|Fruits & Veggies
    healthmarkets|Health Markets
    herbsandspices|Herbs & Spices
    macarons|Macarons
    meats|Meat Shops
    pastashops|Pasta Shops
    popcorn|Popcorn Shops
    seafoodmarkets|Seafood Markets
    tofu|Tofu Shops|*
    streetvendors|Street Vendors
    sugarshacks|Sugar Shacks|*
    tea|Tea Rooms
    torshi|Torshi|*
    tortillas|Tortillas|*
    waterstores|Water Stores
    zapiekanka|Zapiekanka|*
    persian|Persian/Iranian
    """
    
    private static let relax = """
    acnetreatment|Acne Treatment
    barbers|Barbers
    cosmetics|Cosmetics & Beauty Supply
    spas|Day Spas
    eyebrowservices|Eyebrow Services
    eyelashservice|Eyelash Service
    footcare|Foot Care|*
    hair_extensions|Hair Extensions
    hairloss|Hair Loss Centers
    hairremoval|Hair Removal
    laser_hair_removal|Laser Hair Removal
    sugaring|Sugaring
    threadingservices|Threading Services
    waxing|Waxing
    hair|Hair Salons
    blowoutservices|Blow Dry/Out Services
    hairstylists|Hair Stylists
    kidshairsalons|Kids Hair Salons
    menshair|Men’s Hair Salons
    hotsprings|Hot Springs
    makeupartists|Makeup Artists
    massage|Massage
    medicalspa|Medical Spas
    othersalons|Nail Salons
    nailtechnicians|Nail Technicians
    perfume|Perfume
    permanentmakeup|Permanent Makeup
    piercing|Piercing
    skincare|Skin Care
    estheticians|Estheticians
    tanning|Tanning
    spraytanning|Spray Tanning
    tanningbeds|Tanning Beds
    tattoo|Tattoo
    teethwhitening|Teeth Whitening
    """
    
    private static let leisure = """
    arcades|Arcades
    galleries|Art Galleries
    bingo|Bingo Halls
    gardens|Botanical Gardens
    cabaret|Cabaret
    casinos|Casinos
    movietheaters|Cinema
    driveintheater|Drive-In Theater
    outdoormovies|Outdoor Movies
    countryclubs|Country Clubs
    culturalcenter|Cultural Center
    farms|Farms
    attractionfarms|Attraction Farms
    pickyourown|Pick Your Own Farms
    ranches|Ranches
    festivals|Festivals
    hauntedhouses|Haunted Houses
    jazzandblues|Jazz & Blues
    lancenters|LAN Centers
    makerspaces|Makerspaces
    museums|Museums
    artmuseums|Art Museums
    childrensmuseums|Children’s Museums
    musicvenues|Music Venues
    observatories|Observatories
    opera|Opera & Ballet
    paintandsip|Paint & Sip
    theater|Performing Arts
    planetarium|Planetarium
    sportsteams|Professional Sports Teams
    racetracks|Race Tracks
    rodeo|Rodeo
    social_clubs|Social Clubs
    veteransorganizations|Veterans Organizations
    sportsbetting|Sports Betting
    stadiumsarenas|Stadiums & Arenas
    studiotaping|Studio Taping
    psychic_astrology|Supernatural Readings
    astrologers|Astrologers
    mystics|Mystics
    psychicmediums|Psychic Mediums
    psychics|Psychics
    tablaoflamenco|Tablao Flamenco|*
    ticketsales|Ticket Sales
    virtualrealitycenters|Virtual Reality Centers
    wineries|Wineries
    winetastingroom|Wine Tasting Room
    """
    
    private static let local = """
    parklets|Parklets
    publicart|Public Art
    unofficialyelpevents|Unofficial Yelp Events
    yelpevents|Yelp Events
    """
    
}

/// Picks the categories the Discover page samples from.
struct RandomCategory {
    
    /// Everything that suits this person: no adult venues, and no bars or smoking spots
    /// for people who said no to them.
    static func pool(drinker: Bool, smoker: Bool) -> [String] {
        var aliases = Set<String>()
        for mood in yelpCategories.allCases {
            for entry in CategoryCatalog.entries(for: mood) where entry.isWidelyAvailable {
                aliases.insert(entry.alias)
            }
        }
        if !drinker { aliases.subtract(CategoryCatalog.alcohol) }
        if !smoker { aliases.subtract(CategoryCatalog.smoking) }
        return aliases.sorted()
    }
}
