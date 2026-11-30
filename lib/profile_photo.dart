import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'models.dart';
import 'theme.dart';

/// Displays a saved profile image, or the person/pet placeholder.
/// Photos are compressed before saving, so an avatar works on web and Android
/// without requiring local filesystem paths or photo-library permissions.
class ProfilePhotoAvatar extends StatelessWidget {
  const ProfilePhotoAvatar({
    super.key,
    required this.kind,
    this.photoBase64,
    this.initials = '',
    this.size = 54,
  });

  final ProfileKind kind;
  final String? photoBase64;
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(color: MT.mint, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: kind == ProfileKind.pet
          ? Icon(Icons.pets_outlined, size: size * .50, color: MT.forest)
          : initials.isNotEmpty
              ? Text(initials, style: TextStyle(
                  fontSize: size * .34,
                  color: MT.forest,
                  fontWeight: FontWeight.w700,
                ))
              : Icon(Icons.person_outline, size: size * .50, color: MT.forest),
    );

    final encoded = photoBase64;
    if (encoded == null || encoded.isEmpty) return fallback();
    try {
      final bytes = base64Decode(encoded);
      if (bytes.isEmpty) return fallback();
      return ClipOval(
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => fallback(),
        ),
      );
    } catch (_) {
      return fallback();
    }
  }
}

/// A real photo control, shared by the person and pet profile forms.
/// Stores a compressed JPEG/PNG as base64 through the existing profile store.
class ProfilePhotoField extends StatefulWidget {
  const ProfilePhotoField({
    super.key,
    required this.kind,
    required this.photoBase64,
    required this.onChanged,
  });

  final ProfileKind kind;
  final String? photoBase64;
  final ValueChanged<String?> onChanged;

  @override
  State<ProfilePhotoField> createState() => _ProfilePhotoFieldState();
}

class _ProfilePhotoFieldState extends State<ProfilePhotoField> {
  bool _busy = false;

  Future<void> _pick() async {
    if (_busy) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: MT.bg,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: MT.forest),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: MT.forest),
                title: const Text('Take a photo'),
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;
    setState(() => _busy = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 360,
        maxHeight: 360,
        imageQuality: 52,
        requestFullMetadata: false,
      );
      if (picked == null || !mounted) return;
      final Uint8List bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        _notify('The selected image could not be opened.');
        return;
      }
      // SharedPreferences is appropriate for a small thumbnail, not original
      // full-size camera images. Reject anything still too large after resize.
      if (bytes.lengthInBytes > 220000) {
        _notify('Please choose a smaller photo. Maximum thumbnail size is 220 KB.');
        return;
      }
      widget.onChanged(base64Encode(bytes));
    } on PlatformException catch (error) {
      if (mounted) _notify(error.message ?? 'Could not access your photos.');
    } catch (_) {
      if (mounted) _notify('Could not add that image. Please try another photo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notify(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: MT.forest),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = widget.photoBase64?.isNotEmpty ?? false;
    return Row(
      children: [
        Semantics(
          button: true,
          label: hasPhoto ? 'Change profile photo' : 'Add profile photo',
          child: InkWell(
            key: const Key('profile_photo_picker'),
            borderRadius: BorderRadius.circular(40),
            onTap: _busy ? null : _pick,
            child: ProfilePhotoAvatar(
              kind: widget.kind,
              photoBase64: widget.photoBase64,
              size: 56,
            ),
          ),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: InkWell(
            onTap: _busy ? null : _pick,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_busy)
                    const Text('Opening photos…',
                        style: TextStyle(fontWeight: FontWeight.w700, color: MT.forest))
                  else
                    Text(hasPhoto ? 'Change photo' : 'Add a photo',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: MT.forest,
                        )),
                  const SizedBox(height: 5),
                  Text(hasPhoto ? 'Tap to choose another image' : 'Tap to choose an image',
                      style: const TextStyle(fontSize: 12, color: MT.muted)),
                ],
              ),
            ),
          ),
        ),
        if (hasPhoto)
          IconButton(
            tooltip: 'Remove photo',
            icon: const Icon(Icons.close_rounded, color: MT.forest),
            onPressed: _busy ? null : () => widget.onChanged(null),
          ),
      ],
    );
  }
}
