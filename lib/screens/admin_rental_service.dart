import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:animate_do/animate_do.dart';
import 'package:intl/intl.dart';

////////////////////////////////////////////////////////////
/// BACKGROUND
class BackgroundBubbles extends StatelessWidget {
  const BackgroundBubbles({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned(left: -130, top: -50, child: _bubble(380)),
          Positioned(right: -100, top: 120, child: _bubble(270)),
          Positioned(left: -50, bottom: 160, child: _bubble(220)),
        ],
      ),
    );
  }

  Widget _bubble(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.green.withOpacity(0.15),
      ),
    );
  }
}

////////////////////////////////////////////////////////////
/// MAIN PAGE
class ResidentRentalProject extends StatelessWidget {
  const ResidentRentalProject({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFACBEB6),
        body: Stack(
          children: [
            const BackgroundBubbles(),
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  const Text(
                    "PRO-RENT RESIDENT",
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0C3B2E)),
                  ),

                  const SizedBox(height: 10),

                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const TabBar(
                      indicatorColor: Color(0xFF0C3B2E),
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.black54,
                      tabs: [
                        Tab(text: "My Ads", icon: Icon(Icons.list)),
                        Tab(text: "Post Ad", icon: Icon(Icons.post_add)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  const Expanded(
                    child: TabBarView(
                      children: [
                        ResidentAdsManager(),
                        ResidentPostForm(),
                      ],
                    ),
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

////////////////////////////////////////////////////////////
/// ADS LIST
class ResidentAdsManager extends StatelessWidget {
  const ResidentAdsManager({super.key});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;
    final userId = supabase.auth.currentUser?.id;

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase
          .from('rental_ads_with_ratings')
          .stream(primaryKey: ['id'])
          .eq('user_id', userId ?? '')
          .order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final ads = snapshot.data!;

        if (ads.isEmpty) {
          return const Center(child: Text("No Ads Found"));
        }

        return LayoutBuilder(builder: (context, constraints) {
          bool isWide = constraints.maxWidth > 800;

          return GridView.builder(
            padding: const EdgeInsets.all(15),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isWide ? 2 : 1,
              mainAxisExtent: 150,
              crossAxisSpacing: 15,
              mainAxisSpacing: 15,
            ),
            itemCount: ads.length,
            itemBuilder: (context, i) {
              final ad = ads[i];
              final media = ad['media_urls'] as List? ?? [];

              final rating = (ad['avg_rating'] ?? 0).toDouble();

              return FadeInUp(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RentalDetailPage(data: ad),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        media.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(
                                  media[0],
                                  width: 100,
                                  height: 100,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const Icon(Icons.home, size: 60),

                        const SizedBox(width: 10),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(ad['title'] ?? "",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              Text("Rs ${ad['monthly_rent']}"),
                              Text(ad['city'] ?? ""),

                              Row(
                                children: [
                                  const Icon(Icons.star,
                                      size: 16, color: Colors.amber),
                                  Text(rating.toStringAsFixed(1))
                                ],
                              )
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        });
      },
    );
  }
}

////////////////////////////////////////////////////////////
/// DETAIL PAGE
class RentalDetailPage extends StatelessWidget {
  final Map<String, dynamic> data;
  const RentalDetailPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    final rating = (data['avg_rating'] ?? 0).toDouble();
    final media = data['media_urls'] as List? ?? [];

    return Scaffold(
      appBar: AppBar(title: Text(data['title'] ?? "")),
      body: Column(
        children: [
          /// MEDIA
          if (media.isNotEmpty)
            SizedBox(
              height: 250,
              child: PageView(
                children: media.map<Widget>((url) {
                  return Image.network(url, fit: BoxFit.cover);
                }).toList(),
              ),
            ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text("Rs ${data['monthly_rent']}"),
                Text("${data['city']} • ${data['area'] ?? ''}"),

                Row(
                  children: [
                    const Icon(Icons.star, color: Colors.amber),
                    Text(rating.toStringAsFixed(1))
                  ],
                ),

                const SizedBox(height: 20),

                /// COMMENTS
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: supabase
                      .from('ad_comments')
                      .stream(primaryKey: ['id'])
                      .eq('ad_id', data['id']),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const CircularProgressIndicator();

                    final comments = snapshot.data!;
                    return Column(
                      children: comments
                          .map((c) => ListTile(
                                title: Text(c['comment_text']),
                              ))
                          .toList(),
                    );
                  },
                )
              ],
            ),
          ),

          ElevatedButton(
            onPressed: () async {
              await supabase.from('rental_ads').delete().eq('id', data['id']);
              Navigator.pop(context);
            },
            child: const Text("Delete"),
          )
        ],
      ),
    );
  }
}

////////////////////////////////////////////////////////////
/// POST FORM (FULL VERSION)
class ResidentPostForm extends StatefulWidget {
  const ResidentPostForm({super.key});

  @override
  State<ResidentPostForm> createState() => _ResidentPostFormState();
}

class _ResidentPostFormState extends State<ResidentPostForm> {
  final supabase = Supabase.instance.client;
  final picker = ImagePicker();

  bool loading = false;

  final title = TextEditingController();
  final rent = TextEditingController();
  final size = TextEditingController();
  final bedrooms = TextEditingController(text: "1");
  final bathrooms = TextEditingController(text: "1");
  final kitchens = TextEditingController(text: "1");
  final city = TextEditingController();
  final area = TextEditingController();
  final address = TextEditingController();
  final owner = TextEditingController();
  final phone = TextEditingController();

  List<XFile> images = [];
  List<XFile> videos = [];

  Future pickImages() async {
    final imgs = await picker.pickMultiImage();
    if (imgs.isNotEmpty) setState(() => images.addAll(imgs));
  }

  Future pickVideo() async {
    final vid = await picker.pickVideo(source: ImageSource.gallery);
    if (vid != null) setState(() => videos.add(vid));
  }

  Future submit() async {
    setState(() => loading = true);

    List<String> urls = [];

    for (var file in [...images, ...videos]) {
      final bytes = await file.readAsBytes();
      final path =
          "rentals/${DateTime.now().millisecondsSinceEpoch}_${file.name}";

      await supabase.storage.from('prorent-media').uploadBinary(path, bytes);
      urls.add(supabase.storage.from('prorent-media').getPublicUrl(path));
    }

    await supabase.from('rental_ads').insert({
      'title': title.text,
      'monthly_rent': double.parse(rent.text),
      'city': city.text,
      'area': area.text,
      'full_address': address.text,
      'owner_name': owner.text,
      'phone': phone.text,
      'bedrooms': int.parse(bedrooms.text),
      'bathrooms': int.parse(bathrooms.text),
      'kitchens': int.parse(kitchens.text),
      'area_size': double.parse(size.text.isEmpty ? "0" : size.text),
      'media_urls': urls,
      'role': 'resident'
    });

    setState(() {
      loading = false;
      images.clear();
      videos.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      bool wide = c.maxWidth > 800;

      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: wide ? 200 : 20),
        child: Column(
          children: [
            _field(title, "Title"),
            _field(rent, "Rent", num: true),
            _field(size, "Size", num: true),
            _field(bedrooms, "Bedrooms", num: true),
            _field(bathrooms, "Bathrooms", num: true),
            _field(kitchens, "Kitchens", num: true),
            _field(city, "City"),
            _field(area, "Area"),
            _field(address, "Full Address"),
            _field(owner, "Owner Name"),
            _field(phone, "Phone"),

            Row(
              children: [
                Expanded(
                    child: ElevatedButton(
                        onPressed: pickImages, child: const Text("Images"))),
                Expanded(
                    child: ElevatedButton(
                        onPressed: pickVideo, child: const Text("Video"))),
              ],
            ),

            SizedBox(
              height: 80,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: images
                    .map((img) => kIsWeb
                        ? Image.network(img.path)
                        : Image.file(File(img.path)))
                    .toList(),
              ),
            ),

            loading
                ? const CircularProgressIndicator()
                : ElevatedButton(onPressed: submit, child: const Text("POST"))
          ],
        ),
      );
    });
  }

  Widget _field(TextEditingController c, String t, {bool num = false}) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: TextField(
        controller: c,
        keyboardType: num ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: t),
      ),
    );
  }
}