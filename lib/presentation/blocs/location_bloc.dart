import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../core/services/location_service.dart';

// Events
abstract class LocationEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

/// Fetches the GPS location. Only dispatch in automatic-location mode.
class FetchLocation extends LocationEvent {
  final bool forceRefresh;

  /// Background refresh: when a location is already loaded, keep showing it
  /// (no loading state) and keep it if the new fix fails.
  final bool silent;

  /// Completed with true when a location was loaded, false otherwise (also
  /// when the result equals the current state, so no new state is emitted).
  final Completer<bool>? completer;
  FetchLocation({
    this.forceRefresh = false,
    this.silent = false,
    this.completer,
  });
  @override
  List<Object?> get props => [forceRefresh, silent];
}

/// Uses a manually configured location (never touches GPS).
class UpdateLocationManually extends LocationEvent {
  final double latitude;
  final double longitude;
  final String city;

  UpdateLocationManually({
    required this.latitude,
    required this.longitude,
    required this.city,
  });

  @override
  List<Object?> get props => [latitude, longitude, city];
}

// States
abstract class LocationState extends Equatable {
  @override
  List<Object?> get props => [];
}

class LocationInitial extends LocationState {}

class LocationLoading extends LocationState {}

class LocationLoaded extends LocationState {
  final double latitude;
  final double longitude;
  final String city;
  final String country;
  final bool isManual;

  LocationLoaded({
    required this.latitude,
    required this.longitude,
    required this.city,
    required this.country,
    this.isManual = false,
  });

  /// "City, Country" (or just the non-empty part). Empty when the place is
  /// unknown — show the localized `unknown_city` text then.
  String get displayName =>
      [city, country].where((s) => s.trim().isNotEmpty).join(', ');

  bool get isPlaceUnknown => displayName.isEmpty;

  @override
  List<Object?> get props => [latitude, longitude, city, country, isManual];
}

class LocationError extends LocationState {
  final String message;
  final LocationFailure failure;
  LocationError(this.message, {this.failure = LocationFailure.unknown});

  @override
  List<Object?> get props => [message, failure];
}

// BLoC
class LocationBloc extends Bloc<LocationEvent, LocationState> {
  final LocationService _locationService;

  /// Incremented per request so a slow GPS fetch can't overwrite a manual
  /// location chosen in the meantime.
  int _request = 0;

  /// Completes once the system location-permission question (if one is
  /// showing) has been answered, without waiting for the GPS fix.
  Future<void> get permissionQuestion => _locationService.permissionQuestion;

  LocationBloc(this._locationService) : super(LocationInitial()) {
    on<FetchLocation>((event, emit) async {
      final request = ++_request;
      final previous = state;
      final keepPrevious = event.silent && previous is LocationLoaded;
      if (!keepPrevious) emit(LocationLoading());
      try {
        final position = await _locationService.getCurrentPosition(
          forceRefresh: event.forceRefresh,
        );
        final place = await _locationService.getPlace(
          position.latitude,
          position.longitude,
        );
        if (request != _request) {
          event.completer?.complete(false);
          return;
        }
        event.completer?.complete(true);
        emit(
          LocationLoaded(
            latitude: position.latitude,
            longitude: position.longitude,
            city: place.city,
            country: place.country,
          ),
        );
      } on LocationException catch (e) {
        if (!(event.completer?.isCompleted ?? true)) {
          event.completer!.complete(false);
        }
        if (request != _request || keepPrevious) return;
        emit(LocationError(e.message, failure: e.failure));
      } catch (e) {
        if (!(event.completer?.isCompleted ?? true)) {
          event.completer!.complete(false);
        }
        if (request != _request || keepPrevious) return;
        emit(LocationError(e.toString()));
      }
    });

    on<UpdateLocationManually>((event, emit) {
      ++_request;
      emit(
        LocationLoaded(
          latitude: event.latitude,
          longitude: event.longitude,
          city: event.city,
          country: '',
          isManual: true,
        ),
      );
    });
  }
}
