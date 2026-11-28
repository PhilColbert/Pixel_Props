// Copyright 2017, Paul DeMarco.
// All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/compat.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/prop_finder.dart';



class ScanResultTile extends StatelessWidget {
  const ScanResultTile(
      {Key? key, required this.result, this.onTap, this.index = 0})
      : super(key: key);

  final ScanResult result;
  final VoidCallback? onTap;

  /// Position in the list; alternates the LED stripe colours.
  final int index;

  String get _name => result.device.platformName.isNotEmpty
      ? result.device.platformName
      : result.advertisementData.advName;

  Widget _buildTitle(BuildContext context) {
    if (_name.isNotEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _name,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            result.device.remoteId.toString(),
            style: Theme.of(context).textTheme.bodySmall,
          )
        ],
      );
    } else {
      return Text(result.device.remoteId.toString());
    }
  }

  Widget _buildAdvRow(BuildContext context, String title, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.bodySmall),
          SizedBox(
            width: 12.0,
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.apply(color: AppColors.text),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  String getNiceHexArray(List<int> bytes) {
    return '[${bytes.map((i) => i.toRadixString(16).padLeft(2, '0')).join(', ')}]'
        .toUpperCase();
  }

  String? getNiceManufacturerData(Map<int, List<int>> data) {
    if (data.isEmpty) {
      return null;
    }
    List<String> res = [];
    data.forEach((id, bytes) {
      res.add(
          '${id.toRadixString(16).toUpperCase()}: ${getNiceHexArray(bytes)}');
    });
    return res.join(', ');
  }

  String? getNiceServiceData(Map<Guid, List<int>> data) {
    if (data.isEmpty) {
      return null;
    }
    List<String> res = [];
    data.forEach((id, bytes) {
      res.add('${id.toString().toUpperCase()}: ${getNiceHexArray(bytes)}');
    });
    return res.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    if (result.advertisementData.connectable) {
      print("connectable");
      print(_name);
    }

    final PropKind kind = PropKind.fromScan(result);
    final SignalInfo sig = signalInfo(result.rssi);
    final Color tint = index.isEven ? AppColors.cyan : AppColors.orange;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Striped LED edge down the left side
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 5,
            child: CustomPaint(painter: LedStripePainter(flip: index.isOdd)),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.only(left: 12, right: 10),
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.background,
                  border: Border.all(color: tint.withValues(alpha: 0.7), width: 2),
                ),
                child: Center(child: PropIcon(kind.glyph, size: 34)),
              ),
              title: Text(
                _name.isNotEmpty ? _name : 'Unnamed prop',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: heading(size: 15.5, colour: AppColors.text),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SignalBars(
                            rssi: result.rssi, connected: true, size: 15),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            sig.words,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: sig.colour,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                    // Prop type on its own line, so it isn't cut off
                    if (kind.known)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          kind.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.mutedText, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              trailing: RaisedButton(
                child: Text('Connect'),
                color: AppColors.orange,
                textColor: AppColors.onAccent,
                onPressed: (result.advertisementData.connectable) ? onTap : null,
              ),
              children: <Widget>[
                _buildAdvRow(
                    context, 'Prop ID', result.device.remoteId.toString()),
                _buildAdvRow(context, 'Signal', '${result.rssi} dBm'),
                _buildAdvRow(context, 'Complete Local Name',
                    result.advertisementData.advName),
                _buildAdvRow(context, 'Tx Power Level',
                    '${result.advertisementData.txPowerLevel ?? 'N/A'}'),
                _buildAdvRow(
                    context,
                    'Manufacturer Data',
                    getNiceManufacturerData(
                            result.advertisementData.manufacturerData) ??
                        'N/A'),
                _buildAdvRow(
                    context,
                    'Service UUIDs',
                    (result.advertisementData.serviceUuids.isNotEmpty)
                        ? result.advertisementData.serviceUuids
                            .join(', ')
                            .toUpperCase()
                        : 'N/A'),
                _buildAdvRow(
                    context,
                    'Service Data',
                    getNiceServiceData(result.advertisementData.serviceData) ??
                        'N/A'),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
/*
class ServiceTile extends StatelessWidget {
  final BluetoothService service;
  final List<CharacteristicTile> characteristicTiles;

  const ServiceTile({Key key, this.service, this.characteristicTiles})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (characteristicTiles.length > 0) {
      return ExpansionTile(
        title: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Service'),
            Text('0x${service.uuid.toString().toUpperCase()}',
                style: Theme.of(context)
                    .textTheme
                    .body1
                    .copyWith(color: Theme.of(context).textTheme.bodySmall.color))
          ],
        ),
        children: characteristicTiles,
      );
    } else {
      return ListTile(
        title: Text('Service'),
        subtitle:
            Text('0x${service.uuid.toString().toUpperCase()}'),
      );
    }
  }
}



class CharacteristicTile extends StatelessWidget {
  final BluetoothCharacteristic characteristic;
  final List<DescriptorTile> descriptorTiles;
  final VoidCallback onReadPressed;
  final VoidCallback onWritePressed;
  final VoidCallback onWriterPressed;
  final VoidCallback onNotificationPressed;

  const CharacteristicTile(
      {Key key,
      this.characteristic,
      this.descriptorTiles,
      this.onReadPressed,
      this.onWritePressed,
      this.onWriterPressed,
      this.onNotificationPressed})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<int>>(
      stream: characteristic.value,
      initialData: characteristic.lastValue,
      builder: (c, snapshot) {
        final value = snapshot.data;
        return ExpansionTile(
          title: ListTile(
            title: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Characteristic'),
                Text(
                    '0x${characteristic.uuid.toString().toUpperCase()}',
                    style: Theme.of(context).textTheme.bodyMedium.copyWith(
                        color: Theme.of(context).textTheme.bodySmall.color))
              ],
            ),
            subtitle: Text(value.toString()),
            contentPadding: EdgeInsets.all(0.0),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
     
         RaisedButton(child: Text("Go Red"),
                onPressed: onWriterPressed,
                color: Colors.red,
                textColor: Colors.yellow,
                padding: EdgeInsets.fromLTRB(10, 10, 10, 10),
                splashColor: Colors.grey,
              ),  
          RaisedButton(child: Text("Go Blue"),
                onPressed: onWritePressed,
                color: Colors.red,
                textColor: Colors.yellow,
                padding: EdgeInsets.fromLTRB(10, 10, 10, 10),
                splashColor: Colors.grey,
              ),    
           /*   IconButton(
                icon: Icon(
                    characteristic.isNotifying
                        ? Icons.sync_disabled
                        : Icons.sync,
                    color: Theme.of(context).iconTheme.color.withOpacity(0.5)),
                onPressed: onNotificationPressed,
              )*/
            ],
          ),
          children: descriptorTiles,
        );
      },
    );
  }
}

class DescriptorTile extends StatelessWidget {
  final BluetoothDescriptor descriptor;
  final VoidCallback onReadPressed;
  final VoidCallback onWritePressed;

  const DescriptorTile(
      {Key key, this.descriptor, this.onReadPressed, this.onWritePressed})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Descriptor'),
          Text('0x${descriptor.uuid.toString().toUpperCase()}',
              style: Theme.of(context)
                  .textTheme
                  .body1
                  .copyWith(color: Theme.of(context).textTheme.bodySmall.color))
        ],
      ),
      subtitle: StreamBuilder<List<int>>(
        stream: descriptor.value,
        initialData: descriptor.lastValue,
        builder: (c, snapshot) => Text(snapshot.data.toString()),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            icon: Icon(
              Icons.file_download,
              color: Theme.of(context).iconTheme.color.withOpacity(0.5),
            ),
            onPressed: onReadPressed,
          ),
          IconButton(
            icon: Icon(
              Icons.file_upload,
              color: Theme.of(context).iconTheme.color.withOpacity(0.5),
            ),
            onPressed: onWritePressed,
          )
        ],
      ),
    );
  }
}

class AdapterStateTile extends StatelessWidget {
  const AdapterStateTile({Key key, @required this.state}) : super(key: key);

  final BluetoothState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.redAccent,
      child: ListTile(
        title: Text(
          'Bluetooth adapter is ${state.toString().substring(15)}',
          style: Theme.of(context).primaryTextTheme.titleMedium,
        ),
        trailing: Icon(
          Icons.error,
          color: Theme.of(context).primaryTextTheme.titleMedium.color,
        ),
      ),
    );
  }
}

class HoopControlsOuter extends StatefulWidget {

  final BluetoothCharacteristic characteristic;

  HoopControlsOuter(this.characteristic);

  @override
  HoopControls createState() => HoopControls(characteristic);
}

class HoopControls extends State<HoopControlsOuter> {
  
  final BluetoothCharacteristic characteristic;
  final TextEditingController myController = TextEditingController();

double _sliderValue = 5.0;

  HoopControls(this.characteristic);

   bool _isNumeric(String str) {
    if(str == null) {
      return false;
    }
    return double.tryParse(str) != null;
  }
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 10, left: 10),
      child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "Hoop controls",
                style: TextStyle(fontSize: 20, fontStyle: FontStyle.italic),
              ),
              RaisedButton(
                child: Text("Go Red"),
                onPressed: (){ characteristic.write([0x72]); },
                color: Colors.grey,
                textColor: Colors.red,
                padding: EdgeInsets.fromLTRB(10, 10, 10, 10),
                splashColor: Colors.grey,
              ),
              RaisedButton(
                child: Text("Go Blue"),
                onPressed: (){ characteristic.write([0x62]); },
                color: Colors.grey,
                textColor: Colors.blue,
                padding: EdgeInsets.fromLTRB(10, 10, 10, 10),
                splashColor: Colors.grey,
              ),
              RaisedButton(
                child: Text("Go Green"),
                onPressed: (){ characteristic.write([0x67]); },
                color: Colors.grey,
                textColor: Colors.green,
                padding: EdgeInsets.fromLTRB(10, 10, 10, 10),
                splashColor: Colors.grey,
              ),
              TextField(
                maxLength: 20,
                controller: myController,
               // onChanged: (v)=>setState((){_text=v;}),
                decoration: InputDecoration(
                enabledBorder: const OutlineInputBorder(borderSide: const BorderSide(color: Colors.grey, width: 0.0),),
                hintText: 'Enter command text',
                
              ),
            ),
               RaisedButton(
                child: Text("send command"),
                onPressed:() {
                  //characteristic.write([int.parse(myController.text)]); 
                //  characteristic.write([0x67]); 
                List<int> send = [];
                for (int i=0;i<myController.text.length;i++)
                {
                  send.add(myController.text.codeUnits[i]);
                }
                characteristic.write(send);

                /*  return showDialog(
                    context: context,
                    builder: (context) {
                      return AlertDialog(
                        // Retrieve the text the user has entered by using the
                        // TextEditingController.
                        content: Text(myController.text),
                      );
                    },
                  );*/
                },
                color: Colors.grey,
                textColor: Colors.black,
                padding: EdgeInsets.fromLTRB(10, 10, 10, 10),
                splashColor: Colors.grey,
              ),

            Slider(
                        
                  min: 1.0,
                  max: 5.0,
                  divisions: 4,
                  activeColor: Colors.red,
                  inactiveColor: Colors.black,
                  label: 'Set Brightness',
                  onChanged: (newRating) {
                    setState(() => _sliderValue = newRating);
                    List<int> send = [];
                    send.add('b'.toString().codeUnits[0]);
                    send.add(newRating.toInt().toString().codeUnits[0]);
                   characteristic.write(send);
                  },
                  value: _sliderValue
                 ),
                 Image.asset(
                "assets/images/sacred_geo_pink_purple.bmp",
                fit: BoxFit.cover,
                ),
            ],
          ),
      ),
    );
  }
}

*/